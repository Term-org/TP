TP_PKG_HOMEPAGE=https://www.gnu.org/software/bash/
TP_PKG_DESCRIPTION="The GNU Bourne Again shell"
TP_PKG_LICENSE="GPL-3.0-or-later"
TP_PKG_LICENSE_FILES="COPYING"
TP_PKG_VERSION=5.2
TP_PKG_SRCURL="https://ftp.gnu.org/gnu/bash/bash-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SRCURL_MIRRORS="https://ftpmirror.gnu.org/gnu/bash/bash-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=a139c166df7ff4471c5e0733051642ee5556c1cc8a4a78f145583c5c81ab32fb
TP_PKG_DEPENDS="ncurses"
TP_PKG_BUILD_DEPENDS="ncurses"

# The values after the options are the answers of the configure tests that cannot run when cross
# compiling.
tp_step_configure() {
	./configure \
		--host="$TP_HOST" --prefix="$TP_PREFIX" --disable-nls \
		--without-bash-malloc --enable-multibyte --with-curses \
		ac_cv_func_mbsnrtowcs=no \
		bash_cv_dev_fd=whacky \
		bash_cv_dev_stdin=present \
		bash_cv_func_sigsetjmp=present \
		bash_cv_getcwd_malloc=yes \
		bash_cv_job_control_missing=present \
		bash_cv_printf_a_format=yes \
		bash_cv_sys_named_pipes=present \
		bash_cv_sys_siglist=yes \
		bash_cv_unusable_rtsigs=no \
		bash_cv_wcwidth_broken=no
}

# Scripts of other packages start with #!<prefix>/bin/sh, so bash is also installed as sh.
tp_step_install() {
	make install DESTDIR="$TP_STAGE"
	ln -sf bash "$TP_STAGE$TP_PREFIX/bin/sh"
}