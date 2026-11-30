// Opens a new space on the focused space's machine, in that machine's work folder.
// Bound to a key as `mod.open:new-space-here`: it acts once when opened, then closes.

import { View, div } from "gpui-kit";
import { run, props, focused, spaces, closeOverlay } from "herdr";

const FOLDERS = { relax: "/work" };
const DEFAULT_FOLDER = "/home/mycroft/dev";

export default class NewSpaceHere extends View {
  init(_props, _cx) {
    const overlay = props()?.overlay;
    // Only act when opened as an overlay (not when loaded by `herdr-app check`).
    if (!overlay) return;
    const id = focused()?.space;
    const machine = spaces().find((s) => s.id === id)?.machine ?? null;
    run("space.new", { machine: machine ?? "", folder: FOLDERS[machine] ?? DEFAULT_FOLDER });
    closeOverlay(overlay);
  }

  render(_cx) {
    return div();
  }
}
