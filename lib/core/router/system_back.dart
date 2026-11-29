/// What system Back should do at the shell root.
///
/// A pushed route is popped first; otherwise Back walks the tabs to the main
/// screen, and only asks to leave when already there.
enum SystemBackAction { pop, goMain, askExit }

SystemBackAction resolveSystemBack({
  required bool canPop,
  required int currentIndex,
}) {
  if (canPop) return SystemBackAction.pop;
  if (currentIndex != 0) return SystemBackAction.goMain;
  return SystemBackAction.askExit;
}
