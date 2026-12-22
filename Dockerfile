FROM ghcr.io/home-assistant/base:3.24

COPY diagnose.sh /diagnose.sh
RUN chmod 755 /diagnose.sh

CMD ["/diagnose.sh"]
