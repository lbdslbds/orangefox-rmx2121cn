// SPDX-License-Identifier: GPL-3.0-or-later
// MT6360 on RMX2121CN. The brightness attribute alone does not select Torch.
#pragma once
#include <fcntl.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

namespace rmx2121 {
class Torch {
    // MediaTek flashlight_user_arg uses one-based type and colour IDs.
    // The request numbers encode int even though the payload is three ints.
    struct Request { int type_id, ct_id, arg; };
    int fd_ = -1;
    int command(unsigned long code, int value) {
        Request req{1, 1, value};
        return ioctl(fd_, code, &req) < 0 ? -1 : req.arg;
    }
    static int mode() {
        int fd = open("/sys/class/flashlight/mt-flash-led1/mode", O_RDONLY | O_CLOEXEC);
        if (fd < 0) return -1;
        char buf[24] = {};
        ssize_t n = read(fd, buf, sizeof(buf)-1);
        close(fd);
        if (n <= 0) return -1;
        buf[strcspn(buf, "\r\n")] = 0;
        if (strcmp(buf, "Off") == 0) return 0;
        if (strcmp(buf, "Torch") == 0) return 1;
        return -1;
    }
public:
    Torch() = default;
    Torch(const Torch&) = delete;
    Torch& operator=(const Torch&) = delete;
    ~Torch() { if (active()) stop(); }
    bool active() const { return fd_ >= 0; }

    bool stop() {
        if (active()) {
            command(_IOR('S', 115, int), 0);
            command(_IOWR('S', 30, int), 0);
            close(fd_);
            fd_ = -1;
        }
        return mode() == 0;
    }
    bool start() {
        if (active() || mode() != 0) return false;
        fd_ = open("/dev/flashlight", O_RDWR | O_CLOEXEC);
        if (fd_ < 0) return false;
        // Require the table verified on this device. Duty 1 is the low
        // 50 mA continuous torch setting. Never use camera flash mode.
        if (command(_IOWR('S', 225, int), 0) != 31 ||
            command(_IOWR('S', 235, int), 1) != 50 ||
            command(_IOWR('S', 30, int), 1) < 0) {
            close(fd_);
            fd_ = -1;
            return false;
        }
        // The kernel timer also switches the LED off if the UI stops responding.
        if (command(_IOR('S', 100, int), 120000) < 0 ||
            command(_IOR('S', 110, int), 1) < 0 ||
            command(_IOR('S', 115, int), 1) < 0 || mode() != 1) {
            stop();
            return false;
        }
        return true;
    }
    bool refresh() {
        if (!active()) return false;
        if (mode() == 1) return true;
        stop();
        return false;
    }
};
} // namespace rmx2121
