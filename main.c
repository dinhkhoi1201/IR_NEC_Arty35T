
#include "xil_types.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "sleep.h"

/* Dia chi IP NEC */
#define IR_NEC_BASEADDR  0x44A00000U

/* Thanh ghi AXI4-Lite */
#define REG_CTRL        0x00U
#define REG_STATUS      0x04U
#define REG_ADDRESS     0x08U
#define REG_COMMAND     0x0CU

/* Bit trang thai */
#define STATUS_VALID    (1U << 0)
#define STATUS_BUSY     (1U << 1)
#define STATUS_ERROR    (1U << 3)

/* Bit dieu khien */
#define CTRL_ENABLE     0x01U
#define CTRL_CLEAR      0x02U

void NEC_ClearStatus(void)
{
    Xil_Out32(IR_NEC_BASEADDR + REG_CTRL,
              CTRL_ENABLE | CTRL_CLEAR);

    Xil_Out32(IR_NEC_BASEADDR + REG_CTRL,
              CTRL_ENABLE);
}

int main(void)
{
    u32 status;
    u32 address;
    u32 command;

    xil_printf("\r\n");
    xil_printf("================================\r\n");
    xil_printf("       IR NEC DECODER REV 3\r\n");
    xil_printf("       ARTY A7-35T\r\n");
    xil_printf("================================\r\n");

    /* Disable IP */
    Xil_Out32(IR_NEC_BASEADDR + REG_CTRL, 0);

    usleep(1000);

    /* Clear status va enable IP */
    NEC_ClearStatus();

    xil_printf("NEC IP ENABLED!\r\n");
    xil_printf("Waiting for remote control...\r\n");

    while (1)
    {
        status = Xil_In32(
            IR_NEC_BASEADDR + REG_STATUS
        );

        /* Doc khung NEC hop le */
        if (status & STATUS_VALID)
        {
            address = Xil_In32(
                IR_NEC_BASEADDR + REG_ADDRESS
            ) & 0xFFU;

            command = Xil_In32(
                IR_NEC_BASEADDR + REG_COMMAND
            ) & 0xFFU;
        }

        /* Xoa co trang thai sau khi doc */
        if (status & (STATUS_VALID | STATUS_ERROR))
        {
            NEC_ClearStatus();
        }

        /* Hien thi du lieu hop le */
        if (status & STATUS_VALID)
        {
            xil_printf("\r\n");
            xil_printf("===== NEC DATA RECEIVED =====\r\n");

            xil_printf("ADDRESS : 0x%02x\r\n", address);
            xil_printf("COMMAND : 0x%02x\r\n", command);
            xil_printf("STATUS  : 0x%02x\r\n", status);

            xil_printf("DECODE VALID\r\n");
            xil_printf("=============================\r\n");
        }

        /* Xu ly loi doc lap */
        if (status & STATUS_ERROR)
        {
            xil_printf("\r\n");
            xil_printf("DECODER ERROR FLAG DETECTED\r\n");
            xil_printf("ERROR STATUS : 0x%02x\r\n", status);
        }

        usleep(1000);
    }

    return 0;
}
