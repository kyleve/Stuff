#ifndef __APPLE__
#define _GNU_SOURCE
#endif
#include "CArchive.h"
#include <stdio.h>
#include <sys/file.h>

// Some platforms return variable-size records. Read only the terminated
// name, without copying the entire fixed-size Swift import of struct dirent.
const char *mr_next_name(DIR *stream) {
    struct dirent *item = readdir(stream);
    return item ? item->d_name : NULL;
}

int mr_lock_directory(int directory) {
    return flock(directory, LOCK_EX | LOCK_NB);
}

void mr_unlock_directory(int directory) {
    flock(directory, LOCK_UN);
}

// A colliding entry, even an empty directory, must never be replaced.
int mr_install_directory(int source, const char *name, int destination, const char *entry) {
#ifdef __APPLE__
    return renameatx_np(source, name, destination, entry, RENAME_EXCL);
#else
    return renameat2(source, name, destination, entry, RENAME_NOREPLACE);
#endif
}

int mr_exchange(int source, const char *name, int destination, const char *entry) {
#ifdef __APPLE__
    return renameatx_np(source, name, destination, entry, RENAME_SWAP);
#else
    return renameat2(source, name, destination, entry, RENAME_EXCHANGE);
#endif
}
