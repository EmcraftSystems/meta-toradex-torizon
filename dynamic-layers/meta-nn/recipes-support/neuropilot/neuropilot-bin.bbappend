FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# Let members of the video group use the NPU device.
SRC_URI += "file://90-apusys.rules"

do_install:append() {
	install -d ${D}${nonarch_base_libdir}/udev/rules.d
	install -m 0644 ${WORKDIR}/90-apusys.rules ${D}${nonarch_base_libdir}/udev/rules.d/
}

FILES:${PN} += "${nonarch_base_libdir}/udev/rules.d"
