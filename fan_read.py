#!/usr/bin/env python3
import ctypes
import fcntl
import os
import sys

DEVICE = "/dev/i2c-0"
ADDRESS = 0x54
REGISTER = 0xF0

I2C_SLAVE = 0x0703
I2C_SMBUS = 0x0720
I2C_SMBUS_READ = 1
I2C_SMBUS_BYTE_DATA = 2


class SMBusData(ctypes.Union):
    _fields_ = [
        ("byte", ctypes.c_uint8),
        ("word", ctypes.c_uint16),
        ("block", ctypes.c_uint8 * 34),
    ]


class SMBusIoctlData(ctypes.Structure):
    _fields_ = [
        ("read_write", ctypes.c_uint8),
        ("command", ctypes.c_uint8),
        ("size", ctypes.c_uint32),
        ("data", ctypes.POINTER(SMBusData)),
    ]


def main():
    print("=== HS-201P I2C Diagnostic ===", flush=True)

    if not os.path.exists(DEVICE):
        print("I2C device: missing", flush=True)
        return 1

    enabled = os.environ.get("ENABLE_SMBUS_READ", "0") == "1"

    if not enabled:
        try:
            fd = os.open(DEVICE, os.O_RDONLY | os.O_CLOEXEC)
            os.close(fd)
            print("I2C read-only open: OK", flush=True)
        except OSError as exc:
            print(f"I2C open failed: {exc}", flush=True)
            return 1

        print("SMBus transaction: disabled", flush=True)
        return 0

    print("SMBus single-read test: enabled", flush=True)

    try:
        fd = os.open(DEVICE, os.O_RDWR | os.O_CLOEXEC)
    except OSError as exc:
        print(f"I2C open failed: {exc}", flush=True)
        return 1

    try:
        fcntl.ioctl(fd, I2C_SLAVE, ADDRESS)

        data = SMBusData()
        request = SMBusIoctlData(
            read_write=I2C_SMBUS_READ,
            command=REGISTER,
            size=I2C_SMBUS_BYTE_DATA,
            data=ctypes.pointer(data),
        )

        libc = ctypes.CDLL(None, use_errno=True)
        libc.ioctl.argtypes = [
            ctypes.c_int,
            ctypes.c_ulong,
            ctypes.c_void_p,
        ]
        libc.ioctl.restype = ctypes.c_int

        result = libc.ioctl(
            fd,
            I2C_SMBUS,
            ctypes.byref(request),
        )

        if result < 0:
            err = ctypes.get_errno()
            print(
                f"SMBus read failed: errno={err} "
                f"({os.strerror(err)})",
                flush=True,
            )
            return 1

        value = int(data.byte)
        percent = round(value * 100 / 255)

        print("SMBus read: OK", flush=True)
        print(f"Device address: 0x{ADDRESS:02X}", flush=True)
        print(f"Register: 0x{REGISTER:02X}", flush=True)
        print(f"Raw byte: 0x{value:02X} ({value})", flush=True)
        print(f"Equivalent control percent: {percent}%", flush=True)
        print("This is NOT actual fan RPM.", flush=True)

        return 0

    except OSError as exc:
        print(f"I2C operation failed: {exc}", flush=True)
        return 1
    finally:
        os.close(fd)


if __name__ == "__main__":
    sys.exit(main())
