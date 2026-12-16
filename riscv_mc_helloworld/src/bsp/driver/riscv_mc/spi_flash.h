#ifndef SPI_FLASH_H
#define SPI_FLASH_H

#include <stdint.h>

#define SPI_FLASH_CMD_READ_JEDEC_ID   0x9FU
#define SPI_FLASH_CMD_WRITE_ENABLE    0x06U
#define SPI_FLASH_CMD_PAGE_PROGRAM    0x02U
#define SPI_FLASH_CMD_READ_STATUS_REG 0x05U
#define SPI_FLASH_CMD_SECTOR_ERASE    0x20U
#define SPI_FLASH_CMD_READ_DATA       0x03U

#define SPI_FLASH_PAGE_SIZE           256U
#define SPI_FLASH_SECTOR_SIZE         4096U

/* Boot images end before the independently erasable firmware-data sector. */
#define SPI_BOOT_IMAGE_LIMIT          0x00071000UL
#define SPI_FIRMWARE_DATA_START       SPI_BOOT_IMAGE_LIMIT
#define SPI_FIRMWARE_DATA_SIZE        SPI_FLASH_SECTOR_SIZE
#define SPI_FIRMWARE_DATA_END         \
	(SPI_FIRMWARE_DATA_START + SPI_FIRMWARE_DATA_SIZE)

#define SPI_FLASH_STATUS_WIP_BIT      (1U << 0)
#define SPI_FLASH_STATUS_WEL_BIT      (1U << 1)

#define SPI_FLASH_DUMMY_BYTE          0x00U
#define SPI_FLASH_WINBOND_ID          0xEFU

/*
 * Addresses at or above SPI_GOLD_ADDRESS (0x080000 = 512 KB) hold the protected
 * golden image and can only be programmed via JTAG.
 */
#define SPI_GOLD_ADDRESS              524288UL

uint8_t read_flash_ID(void);
int spi_flash_read_jedec_id(uint8_t *manufacturer_id, uint8_t *memory_type,
		uint8_t *capacity_id);
int flash_write_enable(void);
uint8_t flash_read_status(void);
int spi_flash_read_status(uint8_t *status);
int spi_flash_wait_idle(void);
int flash_wait_for_write_ready(void);
int spi_flash_erase_sector(uint32_t sector_address);

/*
 * Programs data into the unprotected SPI flash region (< SPI_GOLD_ADDRESS),
 * erasing 4 KB sectors as needed. Payload bytes are bit-reversed per
 * bootloader/spi_flash.c.
 */
int flash_program_data_with_erase(uint32_t start_address,
		const uint8_t *data_buffer, uint32_t data_len);
int spi_flash_read_data(uint32_t start_address, uint8_t *data_buffer,
		uint32_t data_len);

#endif
