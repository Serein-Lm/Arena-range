FROM ctfmix-repair/uniflag-teamitalyctf-2023-pwn-log-service:latest
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["socat", "-t", "60", "-T", "60", "TCP4-LISTEN:9001,reuseaddr,fork", "EXEC:'/home/ctf/log'"]
