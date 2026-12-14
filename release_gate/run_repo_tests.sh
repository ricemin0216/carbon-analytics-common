#!/usr/bin/env bash
set -euo pipefail
log() { printf '[policyguard-ci] %s\n' "$*"; }
log "wso2: maven.wso2.org blocked by Cloudflare 403; compile patched event-publisher.core with javac + Maven Central jars"
python3 - <<'PY'
import concurrent.futures, os, urllib.request
base = "https://repo.maven.apache.org/maven2/"
rels = [
    "org/apache/axis2/axis2/1.6.1/axis2-1.6.1.jar",
    "org/apache/ws/commons/axiom/axiom-api/1.2.11/axiom-api-1.2.11.jar",
    "org/apache/ws/commons/axiom/axiom-impl/1.2.11/axiom-impl-1.2.11.jar",
    "org/apache/ws/commons/axiom/axiom-dom/1.2.11/axiom-dom-1.2.11.jar",
    "org/wso2/carbon/org.wso2.carbon.core/4.4.26/org.wso2.carbon.core-4.4.26.jar",
    "org/wso2/carbon/org.wso2.carbon.utils/4.4.26/org.wso2.carbon.utils-4.4.26.jar",
    "org/wso2/carbon/org.wso2.carbon.registry.core/4.4.26/org.wso2.carbon.registry.core-4.4.26.jar",
    "org/wso2/carbon/org.wso2.carbon.registry.api/4.4.26/org.wso2.carbon.registry.api-4.4.26.jar",
    "org/wso2/carbon/org.wso2.carbon.application.deployer/4.4.26/org.wso2.carbon.application.deployer-4.4.26.jar",
    "org/wso2/carbon/org.wso2.carbon.base/4.4.26/org.wso2.carbon.base-4.4.26.jar",
    "org/wso2/carbon/org.wso2.carbon.logging/4.4.26/org.wso2.carbon.logging-4.4.26.jar",
    "org/wso2/carbon/org.wso2.carbon.securevault/4.4.26/org.wso2.carbon.securevault-4.4.26.jar",
    "org/wso2/carbon/metrics/org.wso2.carbon.metrics.manager/1.3.4/org.wso2.carbon.metrics.manager-1.3.4.jar",
    "org/wso2/siddhi/siddhi-core/3.2.3/siddhi-core-3.2.3.jar",
    "org/wso2/siddhi/siddhi-query-api/3.2.3/siddhi-query-api-3.2.3.jar",
    "com/google/guava/guava/27.0-jre/guava-27.0-jre.jar",
    "com/google/code/gson/gson/2.5/gson-2.5.jar",
    "com/hazelcast/hazelcast/3.12.13/hazelcast-3.12.13.jar",
    "com/lmax/disruptor/3.3.2/disruptor-3.3.2.jar",
    "commons-lang/commons-lang/2.6/commons-lang-2.6.jar",
    "commons-logging/commons-logging/1.1.1/commons-logging-1.1.1.jar",
    "log4j/log4j/1.2.17/log4j-1.2.17.jar",
    "org/apache/thrift/libthrift/0.9.2/libthrift-0.9.2.jar",
    "xerces/xercesImpl/2.11.0/xercesImpl-2.11.0.jar",
    "org/json/json/20140107/json-20140107.jar",
    "org/slf4j/slf4j-api/1.7.21/slf4j-api-1.7.21.jar",
    "org/wso2/securevault/org.wso2.securevault/1.1.0/org.wso2.securevault-1.1.0.jar",
    "org/osgi/org.osgi.service.component/1.3.0/org.osgi.service.component-1.3.0.jar",
    "org/eclipse/osgi/org.eclipse.osgi/3.7.1/org.eclipse.osgi-3.7.1.jar",
]
out = "/tmp/wso2deps"
os.makedirs(out, exist_ok=True)
def fetch(rel):
    dst = os.path.join(out, rel.rsplit("/", 1)[-1])
    for attempt in range(3):
        try:
            with urllib.request.urlopen(base + rel, timeout=90) as resp:
                data = resp.read()
            open(dst, "wb").write(data)
            return dst
        except Exception:
            if attempt == 2:
                raise
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
    for path in ex.map(fetch, rels):
        print("fetched", path)
PY
mkdir -p /tmp/wso2classes
find components/event-publisher/org.wso2.carbon.event.publisher.core/src/main/java -name '*.java' | sort > /tmp/wso2_sources.txt
SP="components/data-bridge/org.wso2.carbon.databridge.commons/src/main/java:components/application-deployer/org.wso2.carbon.event.application.deployer/src/main/java:components/event-stream/org.wso2.carbon.event.stream.core/src/main/java:components/event-processor-manager/org.wso2.carbon.event.processor.manager.commons/src/main/java:components/event-processor-manager/org.wso2.carbon.event.processor.manager.core/src/main/java:components/event-publisher/org.wso2.carbon.event.output.adapter.core/src/main/java"
javac -J-Duser.language=en -J-Dfile.encoding=UTF-8 -encoding UTF-8 -d /tmp/wso2classes -cp "/tmp/wso2deps/*" -sourcepath "$SP" @/tmp/wso2_sources.txt
test -f /tmp/wso2classes/org/wso2/carbon/event/publisher/core/internal/CarbonEventPublisherService.class
test -f /tmp/wso2classes/org/wso2/carbon/event/publisher/core/internal/util/EventPublisherUtil.class
log "javac compile ok: event-publisher.core sources + internal sourcepath deps"
if command -v syft >/dev/null 2>&1; then
  log "generating SBOM"
  syft dir:. -o cyclonedx-json=sbom.cdx.json
else
  log "syft not installed; SBOM step skipped"
fi
log "done"
