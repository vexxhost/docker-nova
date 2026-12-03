# SPDX-FileCopyrightText: © 2025 VEXXHOST, Inc.
# SPDX-License-Identifier: GPL-3.0-or-later

FROM ghcr.io/vexxhost/openstack-venv-builder:yoga@sha256:785521255fc51d2374f6b9b105745eb545e052bc865f9dc058adc180df03b74e AS build
RUN --mount=type=bind,from=nova,source=/,target=/src/nova,readwrite <<EOF bash -xe
# NOTE: keystonemiddleware===10.8.0 in the builder constraints requires
# PyJWT>=2.4.0, so bump the PyJWT pin to match.
sed 's/^PyJWT===2.3.0$/PyJWT===2.4.0/' /upper-constraints.txt > /tmp/upper-constraints.txt
grep -qx 'PyJWT===2.4.0' /tmp/upper-constraints.txt
# NOTE: The Yoga constraints leave these unpinned on Python 3.10, so pin them
# to the versions shipped in the previous hand-built nova:yoga image.
cat >> /tmp/upper-constraints.txt <<EOC
cachetools===7.1.7
decorator===5.3.1
kombu===5.2.4
MarkupSafe===3.0.3
networkx===3.4.2
numpy===2.2.6
prettytable===3.17.0
pyrsistent===0.20.0
EOC
uv pip install \
    --constraint /tmp/upper-constraints.txt \
        /src/nova
EOF

FROM ghcr.io/vexxhost/python-base:zed@sha256:ba68098ab81b30e454a039fcbe6cde3a8ba5289cc8a6dea5c630f7db59da7a30
RUN \
    groupadd -g 42424 nova && \
    useradd -u 42424 -g 42424 -M -d /var/lib/nova -s /usr/sbin/nologin -c "Nova User" nova && \
    mkdir -p /etc/nova /var/log/nova /var/lib/nova /var/cache/nova && \
    chown -Rv nova:nova /etc/nova /var/log/nova /var/lib/nova /var/cache/nova
ADD https://github.com/novnc/noVNC.git#v1.6.0 /usr/share/novnc
RUN <<EOF bash -xe
apt-get update -qq
apt-get install -qq -y --no-install-recommends \
    ceph-common dmidecode genisoimage iproute2 libosinfo-bin lsscsi lvm2 mdevctl netbase ndctl nfs-common nvme-cli openssh-client ovmf python3-libvirt python3-rados python3-rbd qemu-efi-aarch64 qemu-block-extra qemu-utils sysfsutils udev util-linux swtpm swtpm-tools libtpms0
apt-get clean
rm -rf /var/lib/apt/lists/*
EOF
COPY --from=build --link /var/lib/openstack /var/lib/openstack
