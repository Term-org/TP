TP_PKG_HOMEPAGE=https://github.com/certifi/python-certifi
TP_PKG_DESCRIPTION="The root certificates of Mozilla, used to check the identity of https servers"
TP_PKG_LICENSE="MPL-2.0"
TP_PKG_LICENSE_FILES="LICENSE"
TP_PKG_VERSION=2025.1.31
TP_PKG_SRCURL="https://files.pythonhosted.org/packages/source/c/certifi/certifi-${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=3d5da6925056f6f18f119200434a4780a94263f10d1c21d032a6f6b2baa20651

# The bundle sits where OpenSSL looks for it: <openssldir>/cert.pem.
tp_step_configure() {
	:
}

tp_step_make() {
	:
}

tp_step_install() {
	install -Dm644 certifi/cacert.pem "$TP_STAGE$TP_PREFIX/etc/tls/cert.pem"
}