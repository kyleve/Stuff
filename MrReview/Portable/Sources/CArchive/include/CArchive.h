#ifndef MR_REVIEW_ARCHIVE_H
#define MR_REVIEW_ARCHIVE_H
#include <dirent.h>
const char *mr_next_name(DIR *stream);
int mr_lock_directory(int directory);
void mr_unlock_directory(int directory);
int mr_install_directory(int source, const char *name, int destination, const char *entry);
int mr_exchange(int source, const char *name, int destination, const char *entry);
#endif
