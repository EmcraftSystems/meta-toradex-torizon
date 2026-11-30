# Reuse one persistent TPM primary key instead of adding one on every re-flash,
# and allow the encrypted storage to be a file on the root filesystem.
FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"
SRC_URI:append:lec-mtk1200 = " \
    file://0001-tdx-enc-reuse-one-persistent-TPM-primary-key.patch;patchdir=${WORKDIR} \
    file://0002-tdx-enc-add-a-file-storage-type.patch;patchdir=${WORKDIR} \
"

TDX_ENC_TPM_HANDLE ?= "0x81000000"

# Size in MiB of the file created when TDX_ENC_STORAGE_TYPE is "file".
TDX_ENC_STORAGE_SIZE ?= "4096"

RDEPENDS:${PN}:append:lec-mtk1200 = " coreutils util-linux-fallocate util-linux-losetup"

python () {
    if d.getVar('TDX_ENC_STORAGE_TYPE') != 'file':
        return
    if 'lec-mtk1200' not in (d.getVar('OVERRIDES') or '').split(':'):
        bb.fatal('TDX_ENC_STORAGE_TYPE = "file" is not supported on this machine')
    if d.getVar('TDX_ENC_PRESERVE_DATA') == '1':
        bb.fatal('TDX_ENC_PRESERVE_DATA is not supported with TDX_ENC_STORAGE_TYPE = "file"')
    size = d.getVar('TDX_ENC_STORAGE_SIZE') or ''
    if not size.isdigit() or int(size) == 0:
        bb.fatal("TDX_ENC_STORAGE_SIZE must be a positive number of MiB, not '%s'" % size)
    loc = os.path.normpath(d.getVar('TDX_ENC_STORAGE_LOCATION') or '')
    if not loc.startswith('/var/') or loc.startswith('/var/volatile/'):
        bb.fatal("TDX_ENC_STORAGE_LOCATION must be a file under /var, outside /var/volatile, not '%s'" % loc)
}

do_install:append:lec-mtk1200() {
    sed -i -e 's|@@TDX_ENC_TPM_HANDLE@@|${TDX_ENC_TPM_HANDLE}|g' \
           -e 's|@@TDX_ENC_STORAGE_TYPE@@|${TDX_ENC_STORAGE_TYPE}|g' \
           -e 's|@@TDX_ENC_STORAGE_SIZE@@|${TDX_ENC_STORAGE_SIZE}|g' \
           ${D}${sbindir}/tdx-enc.sh
}
