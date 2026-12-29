/*
 * Copyright 2026 Darkcollective, LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/*
 * A topic pack end to end in node: the manifest, the topic profile, and every vector of `vocab/*.test.json` through the real
 * pack loader and baker core. All topic packs share the test (`packages/packs/test/harness` of the Forge repository), and it
 * reads everything from this pack's manifest, so nothing here changes when the pack does.
 */
import { describeTopicPack } from "../../../packages/packs/test/harness/topic-pack.js";

describeTopicPack(import.meta.url);
