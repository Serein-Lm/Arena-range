FROM code-agi-sg-docker-registry.ap-southeast-1.cr.aliyuncs.com/eflops/ctf-archive:ca-c3ctf-2016-crypto-ichnixwisse-250
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["socat", "TCP-LISTEN:1337,fork,reuseaddr", "EXEC:./verify graph.txt 100,pty,stderr"]
