FROM python:3.12-alpine

COPY diagnose.sh /diagnose.sh
COPY fan_read.py /fan_read.py

RUN chmod 755 /diagnose.sh

CMD ["/diagnose.sh"]
