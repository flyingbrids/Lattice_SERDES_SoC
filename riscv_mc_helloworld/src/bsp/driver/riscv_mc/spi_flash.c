#include "spi_flash.h"

#include <stddef.h>
#include <stdio.h>
#include "spi.h"

#define SPI_FLASH_WIP_TIMEOUT_POLLS 10000U
#define SPI_FLASH_WEL_TIMEOUT_POLLS 1000U

static uint8_t tx_pkt[4U + SPI_FLASH_PAGE_SIZE];
static uint8_t rx_pkt[4U + SPI_FLASH_PAGE_SIZE];

static uint8_t bit_reverse8(uint8_t value)
{
	value = (uint8_t)(((value & 0xF0U) >> 4) | ((value & 0x0FU) << 4));
	value = (uint8_t)(((value & 0xCCU) >> 2) | ((value & 0x33U) << 2));
	value = (uint8_t)(((value & 0xAAU) >> 1) | ((value & 0x55U) << 1));
	return value;
}

static void delay_loops(volatile uint32_t loops)
{
	while (loops--) {
	}
}

static int spi_flash_range_is_protected(uint32_t start_address, uint32_t length)
{
	if (start_address >= SPI_GOLD_ADDRESS)
		return 1;
	if (length > (SPI_GOLD_ADDRESS - start_address))
		return 1;
	return 0;
}

static void fill_address_bytes(uint8_t *buf, uint32_t address)
{
	buf[0] = (uint8_t)((address >> 16) & 0xFFU);
	buf[1] = (uint8_t)((address >> 8) & 0xFFU);
	buf[2] = (uint8_t)(address & 0xFFU);
}

uint8_t read_flash_ID(void)
{
	uint8_t tx[2] = {SPI_FLASH_CMD_READ_JEDEC_ID, SPI_FLASH_DUMMY_BYTE};
	uint8_t rx[2] = {0U, 0U};

	if (spi_transfer_to_slave(SPI_SLAVE_FLASH, tx, rx, 2U) != SPI_STATUS_OK)
		return 0U;

	return rx[1];
}

int spi_flash_read_jedec_id(uint8_t *manufacturer_id, uint8_t *memory_type,
		uint8_t *capacity_id)
{
	uint8_t tx[4] = {
		SPI_FLASH_CMD_READ_JEDEC_ID,
		SPI_FLASH_DUMMY_BYTE,
		SPI_FLASH_DUMMY_BYTE,
		SPI_FLASH_DUMMY_BYTE
	};
	uint8_t rx[4] = {0U, 0U, 0U, 0U};

	if (spi_transfer_to_slave(SPI_SLAVE_FLASH, tx, rx, 4U) != SPI_STATUS_OK)
		return -1;

	if (manufacturer_id != NULL)
		*manufacturer_id = rx[1];
	if (memory_type != NULL)
		*memory_type = rx[2];
	if (capacity_id != NULL)
		*capacity_id = rx[3];

	return 0;
}

int flash_write_enable(void)
{
	uint8_t cmd = SPI_FLASH_CMD_WRITE_ENABLE;

	if (spi_transfer_to_slave(SPI_SLAVE_FLASH, &cmd, NULL, 1U) != SPI_STATUS_OK)
		return -1;

	return 0;
}

int spi_flash_read_status(uint8_t *status)
{
	uint8_t tx[2] = {SPI_FLASH_CMD_READ_STATUS_REG, SPI_FLASH_DUMMY_BYTE};
	uint8_t rx[2] = {0U, 0U};

	if (status == NULL)
		return -1;

	if (spi_transfer_to_slave(SPI_SLAVE_FLASH, tx, rx, 2U) != SPI_STATUS_OK)
		return -1;

	*status = rx[1];
	return 0;
}

uint8_t flash_read_status(void)
{
	uint8_t status = 0U;

	if (spi_flash_read_status(&status) != 0)
		return 0xFFU;

	return status;
}

int spi_flash_wait_idle(void)
{
	uint8_t status = 0U;

	for (uint32_t poll = 0; poll < SPI_FLASH_WIP_TIMEOUT_POLLS; ++poll) {
		if (spi_flash_read_status(&status) != 0)
			return -1;
		if ((status & SPI_FLASH_STATUS_WIP_BIT) == 0U)
			return 0;
		delay_loops(1000U);
	}

	printf("SPI flash Error: Timeout waiting for flash to become idle.\n");
	return -1;
}

int flash_wait_for_write_ready(void)
{
	uint8_t status = 0U;

	if (spi_flash_wait_idle() != 0)
		return -1;

	if (spi_flash_read_status(&status) != 0)
		return -1;

	if ((status & SPI_FLASH_STATUS_WEL_BIT) == 0U) {
		if (flash_write_enable() != 0)
			return -1;

		for (uint32_t poll = 0; poll < SPI_FLASH_WEL_TIMEOUT_POLLS; ++poll) {
			if (spi_flash_read_status(&status) != 0)
				return -1;
			if ((status & SPI_FLASH_STATUS_WEL_BIT) != 0U)
				return 0;
			delay_loops(100U);
		}

		printf("SPI flash Error: Timeout waiting for WEL bit to set.\n");
		return -1;
	}

	return 0;
}

int spi_flash_erase_sector(uint32_t sector_address)
{
	uint8_t pkt[4];

	if ((sector_address % SPI_FLASH_SECTOR_SIZE) != 0U) {
		printf("SPI FLASH Error: sector_address 0x%06lX is not 4KB aligned.\n",
				(unsigned long)sector_address);
		return -1;
	}

	if (spi_flash_range_is_protected(sector_address, SPI_FLASH_SECTOR_SIZE)) {
		printf("SPI FLASH Error: address 0x%06lX is in protected gold region (>= 0x%06lX).\n",
				(unsigned long)sector_address, (unsigned long)SPI_GOLD_ADDRESS);
		return -1;
	}

	if (flash_wait_for_write_ready() != 0)
		return -1;

	pkt[0] = SPI_FLASH_CMD_SECTOR_ERASE;
	fill_address_bytes(&pkt[1], sector_address);

	if (spi_transfer_to_slave(SPI_SLAVE_FLASH, pkt, NULL, 4U) !=
			SPI_STATUS_OK)
		return -1;

	return spi_flash_wait_idle();
}

static int program_page(uint32_t address, const uint8_t *data, uint32_t valid_len)
{
	if (flash_wait_for_write_ready() != 0) {
		printf("SPI FLASH Error: Flash not ready for page program at 0x%06lX.\n",
				(unsigned long)address);
		return -1;
	}

	tx_pkt[0] = SPI_FLASH_CMD_PAGE_PROGRAM;
	fill_address_bytes(&tx_pkt[1], address);
	for (uint32_t i = 0; i < SPI_FLASH_PAGE_SIZE; ++i) {
		tx_pkt[4U + i] = (i < valid_len) ? bit_reverse8(data[i]) : 0xFFU;
	}

	if (spi_transfer_to_slave(SPI_SLAVE_FLASH, tx_pkt, NULL,
			(uint16_t)(4U + SPI_FLASH_PAGE_SIZE)) != SPI_STATUS_OK)
		return -1;

	return spi_flash_wait_idle();
}

int flash_program_data_with_erase(uint32_t start_address,
		const uint8_t *data_buffer, uint32_t data_len)
{
	uint32_t current_address;
	uint32_t pages_to_program;
	uint32_t trailing_bytes;
	const uint8_t *current_data_ptr;

	if (data_len == 0U)
		return 0;

	if (data_buffer == NULL)
		return -1;

	if ((start_address % SPI_FLASH_PAGE_SIZE) != 0U) {
		printf("SPI FLASH Error: start_address 0x%06lX is not 256-byte aligned.\n",
				(unsigned long)start_address);
		return -1;
	}

	if (spi_flash_range_is_protected(start_address, data_len)) {
		printf("SPI FLASH Error: address range 0x%06lX..0x%06lX hits protected gold region (>= 0x%06lX).\n",
				(unsigned long)start_address,
				(unsigned long)(start_address + data_len - 1U),
				(unsigned long)SPI_GOLD_ADDRESS);
		return -1;
	}

	current_address = start_address;
	pages_to_program = data_len / SPI_FLASH_PAGE_SIZE;
	trailing_bytes = data_len % SPI_FLASH_PAGE_SIZE;
	current_data_ptr = data_buffer;

	for (uint32_t page = 0; page < pages_to_program; ++page) {
		if ((current_address % SPI_FLASH_SECTOR_SIZE) == 0U) {
			if (spi_flash_erase_sector(current_address) != 0)
				return -1;
		}

		if (program_page(current_address, current_data_ptr,
				SPI_FLASH_PAGE_SIZE) != 0)
			return -1;

		current_address += SPI_FLASH_PAGE_SIZE;
		current_data_ptr += SPI_FLASH_PAGE_SIZE;
	}

	if (trailing_bytes != 0U) {
		if ((current_address % SPI_FLASH_SECTOR_SIZE) == 0U) {
			if (spi_flash_erase_sector(current_address) != 0)
				return -1;
		}

		if (program_page(current_address, current_data_ptr,
				trailing_bytes) != 0)
			return -1;
	}

	return 0;
}

int spi_flash_read_data(uint32_t start_address, uint8_t *data_buffer,
		uint32_t data_len)
{
	uint32_t remaining;
	uint32_t current_address;
	uint8_t *out_ptr;

	if (data_len == 0U)
		return 0;

	if (data_buffer == NULL)
		return -1;

	if (spi_flash_wait_idle() != 0)
		return -1;

	remaining = data_len;
	current_address = start_address;
	out_ptr = data_buffer;

	while (remaining > 0U) {
		uint32_t chunk = (remaining > SPI_FLASH_PAGE_SIZE) ?
				SPI_FLASH_PAGE_SIZE : remaining;

		tx_pkt[0] = SPI_FLASH_CMD_READ_DATA;
		fill_address_bytes(&tx_pkt[1], current_address);
		for (uint32_t i = 0; i < chunk; ++i) {
			tx_pkt[4U + i] = SPI_FLASH_DUMMY_BYTE;
		}

		if (spi_transfer_to_slave(SPI_SLAVE_FLASH, tx_pkt, rx_pkt,
				(uint16_t)(4U + chunk)) != SPI_STATUS_OK)
			return -1;

		for (uint32_t i = 0; i < chunk; ++i) {
			out_ptr[i] = rx_pkt[4U + i];
		}

		current_address += chunk;
		out_ptr += chunk;
		remaining -= chunk;
	}

	return 0;
}
