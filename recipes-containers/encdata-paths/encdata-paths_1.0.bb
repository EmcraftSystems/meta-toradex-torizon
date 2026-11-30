SUMMARY = "Listed paths in /etc and /var on the tdx-encrypted storage"
DESCRIPTION = "Moves the paths in ENCDATA_PATHS onto the tdx-encrypted \
storage and bind-mounts them on every boot. Docker and containerd do not \
start, and the boot does not complete, when that storage is not mounted."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "\
    file://encdata-paths \
    file://encdata-paths.service \
    file://encdata.conf \
"

S = "${WORKDIR}"

inherit allarch systemd

PACKAGE_ARCH = "${MACHINE_ARCH}"

TDX_ENC_STORAGE_MOUNTPOINT ??= "/run/encdata"

# Absolute paths under /etc or /var; a trailing "/" marks a directory.
ENCDATA_PATHS ??= "/var/lib/docker/"

python () {
    paths = (d.getVar('ENCDATA_PATHS') or '').split()
    if not paths:
        bb.fatal("ENCDATA_PATHS is empty")
    reserved = [d.getVar('TDX_ENC_KEY_DIR'), d.getVar('TDX_ENC_STORAGE_LOCATION'),
                '/var/volatile', '/var/run', '/var/lock']
    reserved = [os.path.normpath(r) for r in reserved if r and r.startswith('/')]
    norm = []
    for entry in paths:
        path = entry.rstrip('/')
        if (os.path.normpath(path) != path or not path.startswith(('/etc/', '/var/'))):
            bb.fatal("ENCDATA_PATHS: '%s' is not a normalised path under /etc or /var" % entry)
        norm.append(path)
    def overlap(a, b):
        return a == b or a.startswith(b + '/') or b.startswith(a + '/')
    for i, a in enumerate(norm):
        for b in norm[i + 1:]:
            if overlap(a, b):
                bb.fatal("ENCDATA_PATHS: '%s' and '%s' overlap" % (a, b))
        for r in reserved:
            if overlap(a, r):
                bb.fatal("ENCDATA_PATHS: '%s' overlaps '%s'" % (a, r))
}

do_install() {
    install -d ${D}${sbindir}
    install -m 0755 ${S}/encdata-paths ${D}${sbindir}
    sed -i -e 's|@MOUNTPOINT@|${TDX_ENC_STORAGE_MOUNTPOINT}|' \
           -e 's|@PATHS@|${ENCDATA_PATHS}|' \
           ${D}${sbindir}/encdata-paths

    install -d ${D}${systemd_system_unitdir}
    install -m 0644 ${S}/encdata-paths.service ${D}${systemd_system_unitdir}
    sed -i 's|@SBINDIR@|${sbindir}|' ${D}${systemd_system_unitdir}/encdata-paths.service

    for unit in docker.service containerd.service; do
        install -d ${D}${systemd_system_unitdir}/$unit.d
        install -m 0644 ${S}/encdata.conf ${D}${systemd_system_unitdir}/$unit.d
    done
}

FILES:${PN} += "${systemd_system_unitdir}"

SYSTEMD_SERVICE:${PN} = "encdata-paths.service"

RDEPENDS:${PN} = "coreutils findutils util-linux-findmnt util-linux-mount tdx-enc-handler"
