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
 * The page entry of the national-crypto pack (PACKS.md section 4.5). The pack has no kinds, so it has no viewers and no
 * parameter helpers; the entry only states the pack API it was written for.
 */
const pack = {
  packApi: 1,
  viewers: {},
  helpers: {},
} as const;

export default pack;
