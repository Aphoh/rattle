#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static void record_read(const char *path, int flags) {
    const char *extension = strrchr(path, '.');
    if ((flags & O_ACCMODE) == O_RDONLY && extension && strcmp(extension, ".oantt") == 0)
        dprintf(STDERR_FILENO, "REPLAY_MODULE %s\n", path);
}

#define WRAP_OPEN(name) \
int name(const char *path, int flags, ...) { \
    int (*real)(const char *, int, ...) = dlsym(RTLD_NEXT, #name); \
    record_read(path, flags); \
    if (flags & O_CREAT) { \
        va_list args; \
        va_start(args, flags); \
        int mode = va_arg(args, int); \
        va_end(args); \
        return real(path, flags, mode); \
    } \
    return real(path, flags); \
}

WRAP_OPEN(open)
WRAP_OPEN(open64)

