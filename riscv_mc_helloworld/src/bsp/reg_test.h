
#ifndef REG_TEST_H_
#define REG_TEST_H_

#define reg_test_assert(cond) if (!(cond)) { printf("%s:%d\n",__FILE__,__LINE__);while(1); }

/* timer_inst register definition */

#define OFFSET_TIMER_INST_INT_STATUS   0X00000000
#define MASK_TIMER_INST_INT_STATUS   0XFFFFFFFF
    

/* uart0_inst register definition */

#define OFFSET_UART0_INST_IER   0X00000004
#define MASK_UART0_INST_IER   0X00000007
    

/* uart1_inst register definition */

#define OFFSET_UART1_INST_IER   0X00000004
#define MASK_UART1_INST_IER   0X00000007
    

uint8_t access_detect(uint32_t reg_addr,  uint32_t offset, uint32_t mask, char *inst_name, char *reg_name);
uint8_t mem_access_test(void);
#endif
