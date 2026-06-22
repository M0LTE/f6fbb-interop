# F6FBB-on-kernel — reproducible KVM/QEMU rig running the last Linux kernel
# that still contains in-kernel AX.25 (6.18 LTS), with F6FBB wired to it over
# AXUDP, for interop-testing pdn-bbs. See README.md.
KVER   ?= 6.18.36
FBBVER ?= 7.0.11
export KVER FBBVER
SHELL  := /bin/bash

.NOTPARALLEL:
.PHONY: all fetch kernel rootfs userland configure image run validate clean distclean help

all: fetch kernel rootfs userland configure firstinit image ## Build the whole rig end-to-end

fetch:     ## Download upstream sources (kernel, ve7fet ax25, LinFBB)
	bash build/05-fetch.sh
kernel:    ## Build the 6.18 LTS kernel with in-kernel AX.25 (-> artifacts/bzImage-$(KVER))
	bash build/10-kernel.sh
rootfs:    ## debootstrap the Debian rootfs + base guest config
	bash build/40-rootfs.sh
userland:  ## Build ve7fet AX.25 (ax25ipd/kissattach/...) + LinFBB in the chroot
	bash build/20-build-in-chroot.sh
configure: ## Install AX.25/FBB config, enable services, generate fbb.conf
	bash build/50-configure.sh
firstinit: ## Pre-create FBB data files (paced Y-feed; needs ax25 on build host)
	bash build/45-fbb-firstinit.sh
image:     ## Assemble the bootable ext4 image (-> artifacts/f6fbb-guest.ext4)
	bash build/60-image.sh

run:       ## Boot the guest (NET=tap default; KVM if /dev/kvm, else TCG). e.g. NET=user make run
	bash run/run-vm.sh
validate:  ## Drive the linbpq AXUDP check against an already-running guest
	bash validator/validate.sh
interop:   ## All-in-one: boot guest (tap) + self-test + linbpq AXUDP validation + teardown
	bash run/interop.sh

clean:     ## Remove the built image
	rm -f artifacts/f6fbb-guest.ext4
distclean: ## Remove all build output and the work tree
	sudo rm -rf work artifacts

help:      ## List targets
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	 awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-10s\033[0m %s\n",$$1,$$2}'
