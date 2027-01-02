// SPDX-License-Identifier: GPL-3.0-or-later
// Orbis Photos - temporary launch diagnostics (v1.0.1).

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Installs a handler that writes uncaught exceptions to <tmp>/orbis-crash.log and stderr.
void OPDiagInstallExceptionHandler(void);

// Appends one line with a UTC time stamp to <tmp>/orbis-crash.log and stderr.
void OPDiagLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);

NS_ASSUME_NONNULL_END
