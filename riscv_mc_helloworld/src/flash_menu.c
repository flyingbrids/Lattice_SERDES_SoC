#include "flash_menu.h"

#include <limits.h>
#include <stdio.h>

#include "apb2fabric.h"
#include "spi_flash.h"
#include "utils.h"

#define TRANSFER_ACK               0x06U
#define TRANSFER_NAK               0x15U
#define TRANSFER_CAN               0x18U
#define FLASH_READ_LINE_SIZE       16U
#define UART_TX_POLL_LIMIT         100000U
#define REGISTER_SNAPSHOT_VERSION  1U
#define REGISTER_SNAPSHOT_HEADER_SIZE 8U
#define REGISTER_SNAPSHOT_CRC_SIZE 2U
#define REGISTER_SNAPSHOT_SIZE \
	(REGISTER_SNAPSHOT_HEADER_SIZE + \
			(APB2FABRIC_RW_REGISTER_COUNT * 2U) + \
			REGISTER_SNAPSHOT_CRC_SIZE)
/* S/P/E frames carry big-endian fields and a CRC-16/XMODEM trailer. */
#define PAGE_TRANSFER_START        0x53U
#define PAGE_TRANSFER_PAGE         0x50U
#define PAGE_TRANSFER_END          0x45U
#define PAGE_TRANSFER_START_TIMEOUT_MS 60000U
#define PAGE_TRANSFER_TIMEOUT_MS   10000U
#define PAGE_TRANSFER_PROGRESS_PAGES 64U

static int terminal_putc_timeout(struct uart_instance *uart, char c)
{
	unsigned int attempts;

	for (attempts = 0U; attempts < UART_TX_POLL_LIMIT; ++attempts) {
		if (uart_putc(uart, (unsigned char)c) == 0U)
			return 0;
	}

	return -1;
}

static int terminal_getc_timeout(struct uart_instance *uart,
		unsigned int timeout_ms, uint8_t *value)
{
	unsigned char byte;

	while (timeout_ms-- > 0U) {
		if (uart_getc(uart, &byte) == 0U) {
			*value = byte;
			return 0;
		}
		delay(1U);
	}

	return -1;
}

static int terminal_read_line(struct uart_instance *uart, const char *prompt,
		char *buffer, size_t size)
{
	size_t length = 0U;
	uint8_t byte;
	int overflow = 0;

	if (size == 0U)
		return -1;

	printf("%s", prompt);
	(void)fflush(stdout);
	for (;;) {
		while (terminal_getc_timeout(uart, 1U, &byte) != 0) {
		}

		if (byte == '\r' || byte == '\n') {
			if (length == 0U)
				continue;
			if (overflow)
				return -1;
			buffer[length] = '\0';
			printf("\n");
			return 0;
		}

		if (byte == '\b' || byte == 0x7FU) {
			if (length > 0U) {
				--length;
				(void)terminal_putc_timeout(uart, '\b');
				(void)terminal_putc_timeout(uart, ' ');
				(void)terminal_putc_timeout(uart, '\b');
			}
			continue;
		}

		if (byte >= 0x20U && byte <= 0x7EU) {
			if (length + 1U >= size) {
				overflow = 1;
				(void)terminal_putc_timeout(uart, '\a');
				continue;
			}
			buffer[length++] = (char)byte;
			(void)terminal_putc_timeout(uart, (char)byte);
		}
	}
}

static int parse_u32(const char *text, unsigned int base, uint32_t *value)
{
	uint32_t parsed = 0U;
	size_t index = 0U;

	if (text[0] == '\0' || (base != 10U && base != 16U))
		return -1;
	if (base == 16U && text[0] == '0' &&
			(text[1] == 'x' || text[1] == 'X'))
		index = 2U;
	if (text[index] == '\0')
		return -1;

	for (; text[index] != '\0'; ++index) {
		unsigned int digit;
		char c = text[index];

		if (c >= '0' && c <= '9')
			digit = (unsigned int)(c - '0');
		else if (base == 16U && c >= 'a' && c <= 'f')
			digit = (unsigned int)(c - 'a') + 10U;
		else if (base == 16U && c >= 'A' && c <= 'F')
			digit = (unsigned int)(c - 'A') + 10U;
		else
			return -1;

		if (digit >= base || parsed > (UINT32_MAX - digit) / base)
			return -1;
		parsed = parsed * base + digit;
	}

	*value = parsed;
	return 0;
}

static int read_menu_value(struct uart_instance *uart, const char *prompt,
		unsigned int base, uint32_t *value)
{
	char input[32];

	if (terminal_read_line(uart, prompt, input, sizeof(input)) != 0 ||
			parse_u32(input, base, value) != 0) {
		printf("Invalid value.\n");
		return -1;
	}

	return 0;
}

static int get_flash_capacity(uint32_t *capacity)
{
	uint8_t manufacturer_id;
	uint8_t memory_type;
	uint8_t capacity_id;

	if (spi_flash_read_jedec_id(&manufacturer_id, &memory_type,
			&capacity_id) != 0) {
		printf("Unable to read SPI flash JEDEC ID.\n");
		return -1;
	}
	if (capacity_id < 16U || capacity_id > 24U) {
		printf("Unsupported SPI flash capacity code 0x%02X.\n",
				(unsigned)capacity_id);
		return -1;
	}

	*capacity = 1UL << capacity_id;
	printf("SPI flash ID: %02X-%02X-%02X, capacity: %lu bytes\n",
			(unsigned)manufacturer_id, (unsigned)memory_type,
			(unsigned)capacity_id, (unsigned long)*capacity);
	return 0;
}

static int flash_range_valid(uint32_t address, uint32_t length,
		uint32_t capacity)
{
	return length != 0U && address < capacity &&
			length <= capacity - address;
}

static uint16_t transfer_crc16_update(uint16_t crc, uint8_t value)
{
	crc ^= (uint16_t)value << 8;
	for (unsigned int bit = 0U; bit < 8U; ++bit) {
		if ((crc & 0x8000U) != 0U)
			crc = (uint16_t)((crc << 1) ^ 0x1021U);
		else
			crc <<= 1;
	}

	return crc;
}

static uint16_t transfer_crc16(uint8_t type, const uint8_t *payload,
		uint32_t length)
{
	uint16_t crc = transfer_crc16_update(0U, type);

	for (uint32_t i = 0U; i < length; ++i)
		crc = transfer_crc16_update(crc, payload[i]);

	return crc;
}

static uint32_t read_u32_be(const uint8_t *data)
{
	return ((uint32_t)data[0] << 24) |
			((uint32_t)data[1] << 16) |
			((uint32_t)data[2] << 8) |
			(uint32_t)data[3];
}

static int page_transfer_getc_timeout(struct uart_instance *uart,
		unsigned int timeout_ms, uint8_t *value)
{
	volatile struct uart_dev *dev;
	uint64_t polls = (uint64_t)timeout_ms * (SYSCLK_KHZ / 12U);

	if (uart == NULL || value == NULL)
		return -1;
	dev = (volatile struct uart_dev *)uart->base;
	if (polls == 0U)
		polls = 1U;
	while (polls-- != 0U) {
		if ((dev->lsr & UART_LSR_RX_RDY_MASK) != 0U) {
			*value = (uint8_t)dev->rxtx;
			return 0;
		}
	}

	return -1;
}

static int page_transfer_read_bytes(struct uart_instance *uart,
		uint8_t *buffer, uint32_t length)
{
	for (uint32_t i = 0U; i < length; ++i) {
		if (page_transfer_getc_timeout(uart, PAGE_TRANSFER_TIMEOUT_MS,
				&buffer[i]) != 0)
			return -1;
	}

	return 0;
}

static int program_page_transfer(struct uart_instance *uart,
		uint32_t capacity)
{
	uint8_t type;
	uint8_t start_payload[10];
	uint8_t page_packet[4U + SPI_FLASH_PAGE_SIZE + 2U];
	uint8_t end_payload[6];
	uint32_t start_address;
	uint32_t expected_pages;
	uint32_t received_pages = 0U;

	printf("Ready for Python page transfer. Waiting for START packet.\n");
	(void)fflush(stdout);
	if (page_transfer_getc_timeout(uart, PAGE_TRANSFER_START_TIMEOUT_MS,
			&type) != 0 || type != PAGE_TRANSFER_START ||
			page_transfer_read_bytes(uart, start_payload,
					sizeof(start_payload)) != 0) {
		printf("Page transfer START packet timed out or was invalid.\n");
		(void)terminal_putc_timeout(uart, (char)TRANSFER_NAK);
		return -1;
	}

	uint16_t expected_crc = transfer_crc16(PAGE_TRANSFER_START,
			start_payload, 8U);
	uint16_t received_crc = ((uint16_t)start_payload[8] << 8) |
			start_payload[9];
	start_address = read_u32_be(start_payload);
	expected_pages = read_u32_be(&start_payload[4]);
	if (expected_crc != received_crc || expected_pages == 0U ||
			(start_address % SPI_FLASH_SECTOR_SIZE) != 0U ||
			start_address >= capacity ||
			expected_pages > (capacity - start_address) /
					SPI_FLASH_PAGE_SIZE ||
			start_address >= SPI_BOOT_IMAGE_LIMIT ||
			expected_pages > (SPI_BOOT_IMAGE_LIMIT - start_address) /
					SPI_FLASH_PAGE_SIZE) {
		printf("Rejected boot image address/count or page checksum; "
				"boot data must stay below 0x%06lX.\n",
				(unsigned long)SPI_BOOT_IMAGE_LIMIT);
		(void)terminal_putc_timeout(uart, (char)TRANSFER_NAK);
		return -1;
	}

	printf("Receiving %lu pages starting at 0x%06lX.\n",
			(unsigned long)expected_pages,
			(unsigned long)start_address);
	(void)fflush(stdout);
	(void)terminal_putc_timeout(uart, (char)TRANSFER_ACK);

	for (;;) {
		if (page_transfer_getc_timeout(uart, PAGE_TRANSFER_TIMEOUT_MS,
				&type) != 0) {
			printf("Page transfer timed out after %lu of %lu pages.\n",
					(unsigned long)received_pages,
					(unsigned long)expected_pages);
			(void)terminal_putc_timeout(uart, (char)TRANSFER_CAN);
			return -1;
		}

		if (type == PAGE_TRANSFER_PAGE) {
			if (page_transfer_read_bytes(uart, page_packet,
					sizeof(page_packet)) != 0) {
				printf("Timed out receiving page packet.\n");
				(void)terminal_putc_timeout(uart, (char)TRANSFER_CAN);
				return -1;
			}

			expected_crc = transfer_crc16(PAGE_TRANSFER_PAGE,
					page_packet, 4U + SPI_FLASH_PAGE_SIZE);
			received_crc = ((uint16_t)page_packet[
					4U + SPI_FLASH_PAGE_SIZE] << 8) |
					page_packet[5U + SPI_FLASH_PAGE_SIZE];
			uint32_t page_address = read_u32_be(page_packet);
			uint32_t next_address = start_address +
					received_pages * SPI_FLASH_PAGE_SIZE;
			if (expected_crc != received_crc ||
					received_pages >= expected_pages ||
					page_address != next_address) {
				printf("Rejected page %lu at 0x%06lX (checksum/order).\n",
						(unsigned long)(received_pages + 1U),
						(unsigned long)page_address);
				(void)terminal_putc_timeout(uart, (char)TRANSFER_NAK);
				continue;
			}

			if (flash_program_data_with_erase(page_address,
					&page_packet[4], SPI_FLASH_PAGE_SIZE) != 0) {
				printf("Flash write failed at 0x%06lX.\n",
						(unsigned long)page_address);
				(void)terminal_putc_timeout(uart, (char)TRANSFER_CAN);
				return -1;
			}

			++received_pages;
			if ((received_pages % PAGE_TRANSFER_PROGRESS_PAGES) == 0U ||
					received_pages == expected_pages) {
				printf("Programmed %lu/%lu pages; next address 0x%06lX.\n",
						(unsigned long)received_pages,
						(unsigned long)expected_pages,
						(unsigned long)(start_address +
								received_pages * SPI_FLASH_PAGE_SIZE));
				(void)fflush(stdout);
			}
			(void)terminal_putc_timeout(uart, (char)TRANSFER_ACK);
			continue;
		}

		if (type == PAGE_TRANSFER_END) {
			if (page_transfer_read_bytes(uart, end_payload,
					sizeof(end_payload)) != 0) {
				printf("Timed out receiving transfer END packet.\n");
				(void)terminal_putc_timeout(uart, (char)TRANSFER_CAN);
				return -1;
			}

			expected_crc = transfer_crc16(PAGE_TRANSFER_END,
					end_payload, 4U);
			received_crc = ((uint16_t)end_payload[4] << 8) |
					end_payload[5];
			if (expected_crc != received_crc ||
					read_u32_be(end_payload) != expected_pages ||
					received_pages != expected_pages) {
				printf("Rejected transfer END packet or page count.\n");
				(void)terminal_putc_timeout(uart, (char)TRANSFER_NAK);
				continue;
			}

			printf("Page programming complete: %lu pages, %lu bytes, "
					"range 0x%06lX..0x%06lX.\n",
					(unsigned long)received_pages,
					(unsigned long)(received_pages *
							SPI_FLASH_PAGE_SIZE),
					(unsigned long)start_address,
					(unsigned long)(start_address +
							received_pages *
							SPI_FLASH_PAGE_SIZE - 1U));
			(void)fflush(stdout);
			(void)terminal_putc_timeout(uart, (char)TRANSFER_ACK);
			return 0;
		}

		if (type == TRANSFER_CAN) {
			(void)terminal_putc_timeout(uart, (char)TRANSFER_ACK);
			printf("Page transfer cancelled by the sender.\n");
			return -1;
		}

		printf("Unknown page transfer command 0x%02X.\n", (unsigned)type);
		(void)terminal_putc_timeout(uart, (char)TRANSFER_CAN);
		return -1;
	}
}

static uint8_t reverse_bits(uint8_t value)
{
	value = (uint8_t)(((value & 0xF0U) >> 4) | ((value & 0x0FU) << 4));
	value = (uint8_t)(((value & 0xCCU) >> 2) | ((value & 0x33U) << 2));
	value = (uint8_t)(((value & 0xAAU) >> 1) | ((value & 0x55U) << 1));
	return value;
}

static int firmware_data_sector_available(void)
{
	uint32_t capacity;

	if (get_flash_capacity(&capacity) != 0)
		return -1;
	if (SPI_FIRMWARE_DATA_END > capacity) {
		printf("Firmware data sector 0x%06lX..0x%06lX exceeds flash capacity.\n",
				(unsigned long)SPI_FIRMWARE_DATA_START,
				(unsigned long)(SPI_FIRMWARE_DATA_END - 1U));
		return -1;
	}

	return 0;
}

static uint16_t register_snapshot_crc(const uint8_t *record)
{
	uint16_t crc = 0U;
	uint32_t crc_length = REGISTER_SNAPSHOT_SIZE -
			REGISTER_SNAPSHOT_CRC_SIZE;

	for (uint32_t i = 0U; i < crc_length; ++i)
		crc = transfer_crc16_update(crc, record[i]);

	return crc;
}

static int read_register_snapshot(
		uint16_t values[APB2FABRIC_RW_REGISTER_COUNT])
{
	uint8_t record[REGISTER_SNAPSHOT_SIZE];
	uint32_t crc_offset = REGISTER_SNAPSHOT_SIZE -
			REGISTER_SNAPSHOT_CRC_SIZE;
	uint16_t expected_crc;
	uint16_t stored_crc;

	if (values == NULL || firmware_data_sector_available() != 0)
		return -1;
	if (spi_flash_read_data(SPI_FIRMWARE_DATA_START, record,
			sizeof(record)) != 0) {
		printf("Failed to read firmware data sector.\n");
		return -1;
	}
	for (uint32_t i = 0U; i < sizeof(record); ++i)
		record[i] = reverse_bits(record[i]);

	if (record[0] != 'R' || record[1] != 'W' ||
			record[2] != 'S' || record[3] != '1') {
		printf("No saved register settings found in the data sector.\n");
		return -1;
	}
	if (record[4] != REGISTER_SNAPSHOT_VERSION ||
			record[5] != APB2FABRIC_RW_REGISTER_COUNT ||
			record[6] != 0U || record[7] != 0U) {
		printf("Saved register settings have an unsupported format.\n");
		return -1;
	}

	expected_crc = register_snapshot_crc(record);
	stored_crc = ((uint16_t)record[crc_offset] << 8) |
			record[crc_offset + 1U];
	if (expected_crc != stored_crc) {
		printf("Saved register settings checksum is invalid.\n");
		return -1;
	}

	for (uint32_t i = 0U; i < APB2FABRIC_RW_REGISTER_COUNT; ++i) {
		uint32_t value_offset = REGISTER_SNAPSHOT_HEADER_SIZE + i * 2U;
		values[i] = ((uint16_t)record[value_offset] << 8) |
				record[value_offset + 1U];
	}

	return 0;
}

static void save_register_settings(struct uart_instance *uart)
{
	uint16_t values[APB2FABRIC_RW_REGISTER_COUNT];
	uint16_t verified_values[APB2FABRIC_RW_REGISTER_COUNT];
	uint8_t record[REGISTER_SNAPSHOT_SIZE];
	char confirmation[8];
	uint32_t crc_offset = REGISTER_SNAPSHOT_SIZE -
			REGISTER_SNAPSHOT_CRC_SIZE;

	if (firmware_data_sector_available() != 0)
		return;

	printf("Saving erases sector 0x%06lX..0x%06lX and replaces its contents.\n",
			(unsigned long)SPI_FIRMWARE_DATA_START,
			(unsigned long)(SPI_FIRMWARE_DATA_END - 1U));
	if (terminal_read_line(uart, "Type y to save current settings: ",
			confirmation, sizeof(confirmation)) != 0 ||
			(confirmation[0] != 'y' && confirmation[0] != 'Y') ||
			confirmation[1] != '\0') {
		printf("Save cancelled.\n");
		return;
	}

	for (uint32_t i = 0U; i < APB2FABRIC_RW_REGISTER_COUNT; ++i) {
		uint16_t reg_index = apb2fabric_rw_register_indices[i];
		if (apb2fabric_reg_read(reg_index, &values[i]) !=
				APB2FABRIC_STATUS_OK) {
			printf("Failed to read R/W register %u; nothing was saved.\n",
					(unsigned)reg_index);
			return;
		}
	}

	record[0] = 'R';
	record[1] = 'W';
	record[2] = 'S';
	record[3] = '1';
	record[4] = REGISTER_SNAPSHOT_VERSION;
	record[5] = APB2FABRIC_RW_REGISTER_COUNT;
	record[6] = 0U;
	record[7] = 0U;
	for (uint32_t i = 0U; i < APB2FABRIC_RW_REGISTER_COUNT; ++i) {
		uint32_t value_offset = REGISTER_SNAPSHOT_HEADER_SIZE + i * 2U;
		record[value_offset] = (uint8_t)(values[i] >> 8);
		record[value_offset + 1U] = (uint8_t)values[i];
	}
	uint16_t crc = register_snapshot_crc(record);
	record[crc_offset] = (uint8_t)(crc >> 8);
	record[crc_offset + 1U] = (uint8_t)crc;

	if (flash_program_data_with_erase(SPI_FIRMWARE_DATA_START, record,
			sizeof(record)) != 0) {
		printf("Failed to save register settings.\n");
		return;
	}
	if (read_register_snapshot(verified_values) != 0)
		return;

	for (uint32_t i = 0U; i < APB2FABRIC_RW_REGISTER_COUNT; ++i) {
		if (verified_values[i] != values[i]) {
			printf("Register settings readback mismatch at register %u.\n",
					(unsigned)apb2fabric_rw_register_indices[i]);
			return;
		}
	}

	printf("Saved and read-verified %u R/W register values in flash.\n",
			(unsigned)APB2FABRIC_RW_REGISTER_COUNT);
}

static void load_register_settings(void)
{
	uint16_t values[APB2FABRIC_RW_REGISTER_COUNT];

	if (read_register_snapshot(values) != 0)
		return;

	for (uint32_t i = 0U; i < APB2FABRIC_RW_REGISTER_COUNT; ++i) {
		uint16_t reg_index = apb2fabric_rw_register_indices[i];
		if (apb2fabric_reg_write(reg_index, values[i]) !=
				APB2FABRIC_STATUS_OK) {
			printf("Failed to write saved value to R/W register %u.\n",
					(unsigned)reg_index);
			return;
		}
	}

	for (uint32_t i = 0U; i < APB2FABRIC_RW_REGISTER_COUNT; ++i) {
		uint16_t reg_index = apb2fabric_rw_register_indices[i];
		uint16_t actual;
		if (apb2fabric_reg_read(reg_index, &actual) !=
				APB2FABRIC_STATUS_OK || actual != values[i]) {
			printf("Failed to verify loaded R/W register %u.\n",
					(unsigned)reg_index);
			return;
		}
	}

	printf("Loaded and verified %u R/W register values.\n",
			(unsigned)APB2FABRIC_RW_REGISTER_COUNT);
}

static void flash_read_menu(struct uart_instance *uart)
{
	uint32_t capacity;
	uint32_t address;
	uint32_t length;
	uint8_t bytes[FLASH_READ_LINE_SIZE];

	if (get_flash_capacity(&capacity) != 0)
		return;
	if (read_menu_value(uart, "Start address (hex): ", 16U, &address) != 0 ||
			read_menu_value(uart, "Length in bytes (decimal): ", 10U,
					&length) != 0)
		return;
	if (!flash_range_valid(address, length, capacity)) {
		printf("Requested range is outside flash or has zero length.\n");
		return;
	}

	for (uint32_t offset = 0U; offset < length;) {
		uint32_t count = length - offset;
		if (count > FLASH_READ_LINE_SIZE)
			count = FLASH_READ_LINE_SIZE;
		if (spi_flash_read_data(address + offset, bytes, count) != 0) {
			printf("Flash read failed at 0x%06lX.\n",
					(unsigned long)(address + offset));
			return;
		}

		printf("%06lX:", (unsigned long)(address + offset));
		for (uint32_t i = 0U; i < count; ++i)
			printf(" %02X", (unsigned)bytes[i]);
		printf("\n");
		offset += count;
	}
}

static void flash_program_pages_menu(struct uart_instance *uart)
{
	uint32_t capacity;
	char confirmation[8];

	if (get_flash_capacity(&capacity) != 0)
		return;

	printf("The Python sender decodes Intel HEX and sends addressed 256-byte boot pages.\n"
			"Data must be contiguous, begin on a 4 KB boundary, and end before 0x%06lX.\n"
			"Programming erases affected 4 KB sectors; data storage starts at 0x%06lX.\n",
			(unsigned long)SPI_BOOT_IMAGE_LIMIT,
			(unsigned long)SPI_FIRMWARE_DATA_START);
	if (terminal_read_line(uart, "Type y to continue: ", confirmation,
			sizeof(confirmation)) != 0 ||
			(confirmation[0] != 'y' && confirmation[0] != 'Y') ||
			confirmation[1] != '\0') {
		printf("Programming cancelled.\n");
		return;
	}

	(void)program_page_transfer(uart, capacity);
}

void flash_menu(struct uart_instance *uart)
{
	char choice[8];

	if (uart == NULL) {
		printf("Flash menu requires a UART instance.\n");
		return;
	}
	uart->blockingRx = 0U;

	for (;;) {
		printf("\nFlash menu\n"
				"  1) Read raw flash (hex dump)\n"
				"  2) Program Intel HEX pages from Python sender\n"
				"  3) Save current R/W register settings\n"
				"  4) Load saved R/W register settings\n");
		if (terminal_read_line(uart, "Select: ", choice, sizeof(choice)) != 0 ||
				choice[1] != '\0') {
			printf("Unknown menu option.\n");
			continue;
		}

		switch (choice[0]) {
		case '1':
			flash_read_menu(uart);
			break;
		case '2':
			flash_program_pages_menu(uart);
			break;
		case '3':
			save_register_settings(uart);
			break;
		case '4':
			load_register_settings();
			break;
		default:
			printf("Unknown menu option.\n");
			break;
		}
	}
}
