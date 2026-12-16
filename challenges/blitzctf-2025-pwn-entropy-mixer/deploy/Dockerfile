FROM ctfmix-repair/uniflag-blitzctf-2025-pwn-entropy-mixer:latest
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["/bin/sh", "-c", "socat -T 300 -d -d TCP-LISTEN:9999,reuseaddr,fork EXEC:\"./chall\",pty,raw,echo=0"]
