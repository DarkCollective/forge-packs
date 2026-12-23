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
 * The worker entry of a topic pack (PACKS.md section 4.5): its vocabulary sources, and nothing else. A topic pack is FL
 * only, with no kinds and no primitives (`topic-profile`, PACKS.md section 2.4). The glob sits here, in the pack, so that
 * Vite transforms it here; it is relative to this file, which is in `src/` and, once compiled, in `dist/`: `vocab/` is one
 * level up either way.
 */
import { createPackProvider } from "@forge/ops";
import type { WorkerPack } from "@forge/ops";

const pack: WorkerPack = {
  packApi: 1,
  provider: createPackProvider({
    fth: import.meta.glob<string>("../vocab/*.fth", {
      query: "?raw",
      import: "default",
      eager: true,
    }),
    prims: {},
  }),
  registerKinds() {
    // A topic pack has no kinds.
  },
};

export default pack;
