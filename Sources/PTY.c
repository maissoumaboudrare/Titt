#include "PTY.h"

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>
#include <util.h>

pid_t titt_pty_start(const char *directory, char *const *environment, int *master) {
    struct winsize size = { .ws_row = 20, .ws_col = 100 };
    pid_t pid = forkpty(master, NULL, NULL, &size);
    if (pid == 0) {
        // This is the child of a multithreaded process. Only use async-signal-safe
        // operations before exec and avoid allocating or entering the Swift runtime.
        sigset_t mask;
        sigemptyset(&mask);
        sigprocmask(SIG_SETMASK, &mask, NULL);
        const int reset[] = { SIGHUP, SIGINT, SIGQUIT, SIGPIPE, SIGCHLD, SIGTSTP, SIGTTIN, SIGTTOU };
        for (size_t i = 0; i < sizeof(reset) / sizeof(*reset); ++i) {
            signal(reset[i], SIG_DFL);
        }
        if (chdir(directory) != 0) {
            const char message[] = "Répertoire de travail indisponible.\n";
            write(STDERR_FILENO, message, sizeof(message) - 1);
            _exit(126);
        }
        char *const arguments[] = {
            "zsh", "-f", "-i", "-o", "NO_ZLE", "-o", "NO_BEEP", NULL
        };
        execve("/bin/zsh", arguments, environment);
        const char message[] = "Impossible de démarrer /bin/zsh.\n";
        write(STDERR_FILENO, message, sizeof(message) - 1);
        _exit(127);
    }
    if (pid < 0) {
        return pid;
    }

    if (fcntl(*master, F_SETFD, FD_CLOEXEC) < 0 || fcntl(*master, F_SETFL, O_NONBLOCK) < 0) {
        int failure = errno;
        close(*master);
        kill(pid, SIGKILL);
        while (waitpid(pid, NULL, 0) < 0 && errno == EINTR) {}
        errno = failure;
        return -1;
    }
    return pid;
}

void titt_pty_hangup(int master, pid_t shell) {
    pid_t foreground = 0;
    if (ioctl(master, TIOCGPGRP, &foreground) == 0 && foreground > 1 &&
        foreground != getpgrp() && foreground != shell) {
        kill(-foreground, SIGHUP);
    }
    kill(-shell, SIGHUP);
    kill(shell, SIGHUP);
}
