# Matched 10,000-case GC endurance

Follow-up to TestBench #29 and SpecDrive #43/#39. The workflow uses the immutable experimental SpecDrive pin 04b4db4, the unchanged synthetic CRM workload, Node 22 and Ruby 4 on a single runner. Fresh Ruby/Node processes per scale and arm; no worker recycling inside an arm. Natural GC control and explicit GC experiment both collect pre-reset and post-reset memory at ordinal 1, every 25th scenario and the final scenario. The forced arm additionally collects post-GC memory (401 calls at 10,000).

Before either long arm begins, the workflow requires both 100/1,000-case arms and their final DB audits to pass, with matched example ID digests, identical resolved lockfile/workload digests, and matching Node/npm versions. This repeats the short gate on the same runner as the long arms rather than relying on an earlier run. The comparison script also checks both long arms and preserves their metrics alongside raw artifacts.

The forced-GC-specific HWM anomaly recording from #29 is retained; natural mode remains strict. A decreasing observed HWM is not a reliable lifetime peak. No default changes, no leak-absence claim. One ordered sample per arm is an endurance diagnostic, not a statistically rigorous speed comparison. Do not merge while #29 or the long run is unvalidated. Any future GC policy or interval optimization is a separate experiment.
