import 'package:hexa/infrastructure/ui/widgets/rounded_chrome_button.dart';
import 'package:material_ui/material_ui.dart';

/// Shared [AppBar] with top and horizontal margins matching the Home screen
/// header (`20px` left/right, `24px` top, `14px` bottom around `42px` rounded
/// chrome icon buttons).
final class HexaAppBar extends StatelessWidget implements PreferredSizeWidget {
  static const double toolbarHeight = 80.0;
  static const double horizontalMargin = 20.0;
  static const double _topOffset = 10.0;
  static const double _leadingSlotExtent = 48.0;
  static const double _titleGap = 12.0;

  final Key backButtonKey;
  final String backTooltip;
  final VoidCallback onBack;
  final Widget title;
  final List<Widget>? actions;

  const HexaAppBar({
    super.key,
    required this.backButtonKey,
    required this.backTooltip,
    required this.onBack,
    required this.title,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final trailingActions = actions;
    return AppBar(
      toolbarHeight: toolbarHeight,
      leadingWidth: horizontalMargin + _leadingSlotExtent + _titleGap,
      titleSpacing: 0,
      leading: Padding(
        padding: const EdgeInsets.only(left: horizontalMargin, top: _topOffset),
        child: Align(
          alignment: Alignment.centerLeft,
          child: RoundedChromeIconButton(
            buttonKey: backButtonKey,
            icon: Icons.arrow_back_rounded,
            tooltip: backTooltip,
            onPressed: onBack,
          ),
        ),
      ),
      title: Padding(
        padding: const EdgeInsets.only(top: _topOffset),
        child: title,
      ),
      actions: trailingActions == null
          ? null
          : [
              for (var i = 0; i < trailingActions.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    top: _topOffset,
                    right: i == trailingActions.length - 1
                        ? horizontalMargin
                        : 8.0,
                  ),
                  child: Center(child: trailingActions[i]),
                ),
            ],
    );
  }
}
