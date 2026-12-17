FROM ctfmix-repair/uniflag-backdoorctf-2023-pwn-pizzeria:latest
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["/bin/sh", "-c", "socat TCP-LISTEN:1337,reuseaddr,fork EXEC:\"/challenge/ld-linux-x86-64.so.2 --library-path /challenge /challenge/chal\",pty,stderr,setsid"]
