// Bridging header for the vendored Telegram TinyASR C API (libtinyasr.a)
// and zlib (used to unpack the .gz model files downloaded from Hugging Face).
#import "Vendor/TinyASR/tinyasr.h"
#import <zlib.h>
