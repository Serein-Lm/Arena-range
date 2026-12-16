FROM code-agi-sg-docker-registry.ap-southeast-1.cr.aliyuncs.com/eflops/ctf-archive:ca-bsidesahmedabadctf-2021-pwn-shared-knote
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["sh", "-c", "exec qemu-system-x86_64 -m 64M -smp 2 -no-reboot -kernel bzImage -initrd rootfs.cpio -append 'console=ttyS0 loglevel=3 oops=panic panic=-1 pti=on kaslr' -cpu kvm64 -monitor /dev/null -net none -display none -serial tcp:0.0.0.0:1337,server,nowait"]
