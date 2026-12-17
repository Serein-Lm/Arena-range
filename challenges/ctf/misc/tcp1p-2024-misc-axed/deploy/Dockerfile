FROM ctfmix-repair/uniflag-tcp1p-2024-misc-axed:latest
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["/bin/sh", "-c", "echo \"TCP1P{py7h0n_m374_7r1ck_n3v3r_6375_4x3d_52066ed3d3}\" > /flag-$(head -c8 /dev/urandom | md5sum | tr -cd \"[:alnum:]\") && socat -dd TCP4-LISTEN:5000,fork,reuseaddr EXEC:\"./run\",su=nobody"]
