#ifndef TITT_PTY_H
#define TITT_PTY_H

#include <sys/types.h>

/// Start a local interactive zsh with a controlling terminal. Returns a PID or -1 with errno.
pid_t titt_pty_start(const char *directory, char *const *environment, int *master);
/// Send a hangup to the active terminal job and its shell.
void titt_pty_hangup(int master, pid_t shell);

#endif
