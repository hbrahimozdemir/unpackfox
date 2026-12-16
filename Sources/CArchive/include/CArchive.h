// macOS SDK libarchive'in dylib'ini içerir ama başlık dosyalarını içermez.
// Bu dosya, UnpackFox'nun kullandığı libarchive fonksiyonlarını bildirir.
// libarchive: BSD-2-Clause, https://www.libarchive.org
#ifndef CARCHIVE_H
#define CARCHIVE_H

#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <time.h>

struct archive;
struct archive_entry;

#define ARCHIVE_EOF      1
#define ARCHIVE_OK       0
#define ARCHIVE_RETRY  (-10)
#define ARCHIVE_WARN   (-20)
#define ARCHIVE_FAILED (-25)
#define ARCHIVE_FATAL  (-30)

#define ARCHIVE_EXTRACT_PERM              0x0002
#define ARCHIVE_EXTRACT_TIME              0x0004
#define ARCHIVE_EXTRACT_NO_OVERWRITE      0x0008
#define ARCHIVE_EXTRACT_SECURE_SYMLINKS   0x0100
#define ARCHIVE_EXTRACT_SECURE_NODOTDOT   0x0200

#define UNPACKFOX_AE_IFMT  0170000
#define UNPACKFOX_AE_IFREG 0100000
#define UNPACKFOX_AE_IFLNK 0120000
#define UNPACKFOX_AE_IFDIR 0040000

/* Genel */
const char *archive_error_string(struct archive *);
int archive_errno(struct archive *);
const char *archive_format_name(struct archive *);
int64_t archive_filter_bytes(struct archive *, int);

/* Okuma */
struct archive *archive_read_new(void);
int archive_read_support_filter_all(struct archive *);
int archive_read_support_format_all(struct archive *);
int archive_read_set_options(struct archive *, const char *);
int archive_read_add_passphrase(struct archive *, const char *);
int archive_read_open_filename(struct archive *, const char *, size_t);
int archive_read_open_filenames(struct archive *, const char **, size_t);
int archive_read_next_header(struct archive *, struct archive_entry **);
ssize_t archive_read_data(struct archive *, void *, size_t);
int archive_read_data_block(struct archive *, const void **, size_t *, int64_t *);
int archive_read_data_skip(struct archive *);
int archive_read_has_encrypted_entries(struct archive *);
int archive_read_close(struct archive *);
int archive_read_free(struct archive *);

/* Diskten okuma (arşive eklerken dosya bilgisi için) */
struct archive *archive_read_disk_new(void);
int archive_read_disk_set_standard_lookup(struct archive *);
#define ARCHIVE_READDISK_NO_XATTR 0x0010
#define ARCHIVE_READDISK_NO_ACL   0x0020
int archive_read_disk_set_behavior(struct archive *, int);
int archive_read_free(struct archive *);
int archive_read_disk_entry_from_file(struct archive *, struct archive_entry *, int, const struct stat *);

/* Yazma */
struct archive *archive_write_new(void);
int archive_write_set_format_zip(struct archive *);
int archive_write_set_format_7zip(struct archive *);
int archive_write_set_format_pax_restricted(struct archive *);
int archive_write_add_filter_none(struct archive *);
int archive_write_add_filter_gzip(struct archive *);
int archive_write_add_filter_bzip2(struct archive *);
int archive_write_add_filter_xz(struct archive *);
int archive_write_add_filter_zstd(struct archive *);
int archive_write_set_options(struct archive *, const char *);
int archive_write_set_passphrase(struct archive *, const char *);
int archive_write_open_filename(struct archive *, const char *);
int archive_write_header(struct archive *, struct archive_entry *);
ssize_t archive_write_data(struct archive *, const void *, size_t);
ssize_t archive_write_data_block(struct archive *, const void *, size_t, int64_t);
int archive_write_finish_entry(struct archive *);
int archive_write_close(struct archive *);
int archive_write_free(struct archive *);

/* Diske yazma (çıkartma) */
struct archive *archive_write_disk_new(void);
int archive_write_disk_set_options(struct archive *, int);
int archive_write_disk_set_standard_lookup(struct archive *);

/* Girdi (entry) */
struct archive_entry *archive_entry_new(void);
struct archive_entry *archive_entry_clone(struct archive_entry *);
void archive_entry_free(struct archive_entry *);
const char *archive_entry_pathname(struct archive_entry *);
const char *archive_entry_pathname_utf8(struct archive_entry *);
const char *archive_entry_hardlink(struct archive_entry *);
const char *archive_entry_symlink(struct archive_entry *);
void archive_entry_copy_pathname(struct archive_entry *, const char *);
int archive_entry_update_pathname_utf8(struct archive_entry *, const char *);
void archive_entry_copy_hardlink(struct archive_entry *, const char *);
void archive_entry_copy_sourcepath(struct archive_entry *, const char *);
int64_t archive_entry_size(struct archive_entry *);
int archive_entry_size_is_set(struct archive_entry *);
time_t archive_entry_mtime(struct archive_entry *);
mode_t archive_entry_filetype(struct archive_entry *);
mode_t archive_entry_perm(struct archive_entry *);
void archive_entry_set_perm(struct archive_entry *, mode_t);
int archive_entry_is_encrypted(struct archive_entry *);

#endif
