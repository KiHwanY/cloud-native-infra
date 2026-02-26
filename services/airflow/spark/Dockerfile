# 베이스는 기환님이 올려주신거로
FROM 192.168.2.4/library/spark:3.5.1

USER root

# 필수 라이브러리 다운로드 (S3, Delta, Iceberg)
RUN wget -qO /opt/spark/jars/hadoop-aws-3.3.4.jar https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/3.3.4/hadoop-aws-3.3.4.jar && \
    wget -qO /opt/spark/jars/aws-java-sdk-bundle-1.12.262.jar https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/1.12.262/aws-java-sdk-bundle-1.12.262.jar && \
    wget -qO /opt/spark/jars/delta-spark_2.12-3.1.0.jar https://repo1.maven.org/maven2/io/delta/delta-spark_2.12/3.1.0/delta-spark_2.12-3.1.0.jar && \
    wget -qO /opt/spark/jars/delta-storage-3.1.0.jar https://repo1.maven.org/maven2/io/delta/delta-storage/3.1.0/delta-storage-3.1.0.jar && \
    wget -qO /opt/spark/jars/iceberg-spark-runtime-3.5_2.12-1.5.0.jar https://repo1.maven.org/maven2/org/apache/iceberg/iceberg-spark-runtime-3.5_2.12/1.5.0/iceberg-spark-runtime-3.5_2.12-1.5.0.jar

# JAR 파일 권한 부여
RUN chmod 644 /opt/spark/jars/*.jar

USER 185
