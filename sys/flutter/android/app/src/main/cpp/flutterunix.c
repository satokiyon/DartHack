#include "flutter_compat.h"
#include "hack.h"

extern void debuglog(const char *fmt, ...);
extern boolean recover_savefile(void);

#include <errno.h>
#include <sys/stat.h>
#if defined(NO_FILE_LINKS) || defined(SUNOS4) || defined(POSIX_TYPES)
#include <fcntl.h>
#endif

static struct stat buf;

void regularize(char *s)
{
	register char *lp;

	while((lp=strchr(s, '.')) || (lp=strchr(s, '/')) || (lp=strchr(s,' ')) || (lp=strchr(s,':')))
		*lp = '_';
}

int eraseoldlocks(void)
{
	register int i;

	for(i = 1; i <= MAXDUNGEON*MAXLEVEL + 1; i++) {
		set_levelfile_name(gl.lock, i);
		(void) unlink(fqname(gl.lock, LEVELPREFIX, 0));
	}
	set_levelfile_name(gl.lock, 0);
	if (unlink(fqname(gl.lock, LEVELPREFIX, 0)))
		return(0);
	return(1);
}

static boolean g_getlock_failed = FALSE;

boolean getlock_failed(void)
{
	return g_getlock_failed;
}

void getlock(void)
{
	register int i = 0, fd, c;
	const char *fq_lock;
	const char *fq_save;

	g_getlock_failed = FALSE;

	if (!lock_file(HLOCK, LOCKPREFIX, 10))
	{
		wait_synch();
		error("%s", "");
	}

	regularize(gl.lock);
	set_levelfile_name(gl.lock, 0);

	set_savefile_name(TRUE);
	fq_save = fqname(gs.SAVEF, SAVEPREFIX, 0);
	fq_lock = fqname(gl.lock, LEVELPREFIX, 1);
	if (file_exists(fq_save)) {
		debuglog("getlock: valid savefile '%s' exists. Bypassing recover_savefile.", fq_save);
		goto gotlock;
	}

	{
		int open_flags = O_RDONLY;
#ifdef O_BINARY
		open_flags |= O_BINARY;
#endif
		if ((fd = open(fq_lock, open_flags)) == -1)
		{
			if (errno == ENOENT)
				goto gotlock;
			perror(fq_lock);
			unlock_file(HLOCK);
			error("Cannot open %s", fq_lock);
		}
		/* DartHack: PID のみ書き込まれた未チェックポイント状態の .0 ファイルは
		   チュートリアル中や開始直後の強制終了による残存のため、破損扱いせず
		   ロックを掃除してそのまま新規開始へ進む（lseek エラー -1 は除外） */
		off_t lock_size = lseek(fd, 0L, SEEK_END);
		(void) close(fd);
		if (lock_size >= 0 && lock_size <= (off_t) sizeof(svh.hackpid)) {
			debuglog("getlock: lockfile '%s' has no checkpoint data (size=%ld). Starting fresh.", fq_lock, (long) lock_size);
			goto gotlock;
		}
	}

	if(!recover_savefile())
	{
		(void) eraseoldlocks();
		unlock_file(HLOCK);
		g_getlock_failed = TRUE;
		exit_nhwindows("セーブデータの復元に失敗したため破損データを削除しました。次回起動時は新規ゲームから開始します。");
		return;
	}

gotlock:
	(void) eraseoldlocks();
	fd = creat(fq_lock, FCMASK);
	unlock_file(HLOCK);
	if(fd == -1)
	{
		error("cannot creat lock file (%s).", fq_lock);
	}
	else
	{
		if(write(fd, (genericptr_t) &svh.hackpid, sizeof(svh.hackpid)) != sizeof(svh.hackpid))
		{
			error("cannot write lock (%s)", fq_lock);
		}
		if(close(fd) == -1)
		{
			error("cannot close lock (%s)", fq_lock);
		}
	}
}

boolean
file_exists(const char *path)
{
	/* DartHack: Windows (FLUTTER_WIN32) の日本語 UTF-8 パスにも対応するため
	   flutter_compat.h でラップ済みの access() を使用する */
	return (boolean) (access(path, F_OK) == 0);
}

boolean
check_user_string(const char *optstr)
{
	int pwlen;
	const char *eop, *w;
	char *pwname = svp.plname;

	if (!*optstr)
		return FALSE;
	if (optstr[0] == '*')
		return TRUE; /* allow any user */
	if (!pwname || !*pwname)
		return FALSE;
	pwlen = (int) strlen(pwname);
	eop = eos((char *) optstr);
	w = optstr;
	while (w + pwlen <= eop) {
		if (!*w)
			break;
		if (!strncmpi(w, pwname, pwlen)
		    && (w[pwlen] == ',' || w[pwlen] == '\0'))
			return TRUE;
		while (*w && *w != ',')
			w++;
		if (*w == ',')
			w++;
	}
	return FALSE;
}

/* Missing Unix / Terminal Compatibility Stubs for Flutter Port */
void sethanguphandler(void (*f)(int)) { (void)f; }
void introff(void) {}
void intron(void) {}
int child(int x) { (void)x; return 0; }
void more(void) {}
void linux_mapon(void) {}
void linux_mapoff(void) {}
void win_tty_init(void) {}
int dosh(void) { return 0; }




#ifdef FLUTTER_WIN32
void getioctls(void) {}
void setioctls(void) {}
void getwindowsz(void) {}

ATTRNORETURN void error(const char *s, ...) {
    va_list ap;
    char buf[BUFSZ];
    va_start(ap, s);
    vsnprintf(buf, sizeof(buf), s, ap);
    va_end(ap);
    debuglog("NetHack error: %s", buf);
    extern void nethack_exit(int code);
    nethack_exit(1);
    abort();
}

int dosuspend(void) { return 0; }
int fork(void) { return -1; }
int setgid(int gid) { (void)gid; return -1; }
int getgid(void) { return 0; }
int setuid(int uid) { (void)uid; return -1; }
FILE *popen(const char *command, const char *mode) { (void)command; (void)mode; return NULL; }
int pclose(FILE *stream) { (void)stream; return -1; }
#endif
