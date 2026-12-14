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
 * The error constructor of the primitives in `prims/`: a private copy of `rangeFailure` of `prim-util.ts` of the core ops
 * package, which `@forge/ops` does not export. This file is not in `prims/` because every file there is loaded as a
 * vocabulary's primitive module.
 */
import { ForgeError } from "@forge/lang";

/** `E_RANGE`: a bad argument value. */
export function rangeFailure(message: string, detail: Record<string, unknown> = {}): ForgeError {
  return new ForgeError({ code: "E_RANGE", message, detail });
}
