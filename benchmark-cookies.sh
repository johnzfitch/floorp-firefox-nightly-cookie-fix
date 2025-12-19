#!/bin/bash
# Cookie performance benchmark - compare synchronous=OFF vs NORMAL

PROFILE_DIR=$(mktemp -d)
RESULTS_FILE="cookie-benchmark-results.txt"

echo "=== Cookie Performance Benchmark ===" | tee "$RESULTS_FILE"
echo "Date: $(date)" | tee -a "$RESULTS_FILE"
echo "Profile: $PROFILE_DIR" | tee -a "$RESULTS_FILE"
echo "" | tee -a "$RESULTS_FILE"

# JS benchmark to inject
BENCHMARK_JS='
(async () => {
  const iterations = 1000;

  // Clear existing cookies
  document.cookie.split(";").forEach(c => {
    document.cookie = c.trim().split("=")[0] + "=;expires=Thu, 01 Jan 1970 00:00:00 GMT";
  });

  // Benchmark cookie writes
  const start = performance.now();
  for (let i = 0; i < iterations; i++) {
    document.cookie = `bench${i}=value${i}; path=/`;
  }
  const writeTime = performance.now() - start;

  // Benchmark cookie reads
  const readStart = performance.now();
  for (let i = 0; i < iterations; i++) {
    const _ = document.cookie;
  }
  const readTime = performance.now() - readStart;

  console.log(`BENCHMARK_RESULTS:writes=${writeTime.toFixed(2)}ms,reads=${readTime.toFixed(2)}ms,iterations=${iterations}`);
  return { writeTime, readTime, iterations };
})();
'

benchmark_browser() {
    local browser_path="$1"
    local browser_name="$2"

    echo "Testing: $browser_name" | tee -a "$RESULTS_FILE"
    echo "Path: $browser_path" | tee -a "$RESULTS_FILE"

    # Count fsyncs during startup + cookie operations
    echo "Counting fsync calls..." | tee -a "$RESULTS_FILE"

    timeout 30 strace -c -e fsync,fdatasync "$browser_path" \
        --headless \
        --profile "$PROFILE_DIR" \
        "data:text/html,<script>$BENCHMARK_JS</script>" \
        2>&1 | grep -E "fsync|fdatasync|calls" | tee -a "$RESULTS_FILE"

    echo "" | tee -a "$RESULTS_FILE"
}

echo "=== Test 1: Current Floorp (synchronous=OFF) ===" | tee -a "$RESULTS_FILE"
if command -v floorp &> /dev/null; then
    benchmark_browser "floorp" "Floorp (baseline)"
else
    echo "Floorp not found, skipping baseline" | tee -a "$RESULTS_FILE"
fi

echo "" | tee -a "$RESULTS_FILE"
echo "=== Test 2: Patched Firefox (synchronous=NORMAL) ===" | tee -a "$RESULTS_FILE"
PATCHED_FF="$HOME/dev/firefox-patched/firefox/obj-ff-nightly/dist/bin/firefox"
if [[ -f "$PATCHED_FF" ]]; then
    benchmark_browser "$PATCHED_FF" "Patched Firefox Nightly"
else
    echo "Patched Firefox not built yet" | tee -a "$RESULTS_FILE"
fi

# Cleanup
rm -rf "$PROFILE_DIR"

echo "" | tee -a "$RESULTS_FILE"
echo "Results saved to: $RESULTS_FILE" | tee -a "$RESULTS_FILE"
