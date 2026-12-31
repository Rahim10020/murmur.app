import 'package:material_ui/material_ui.dart';

import '../../../l10n/strings_scope.dart';
import '../../../shared/widgets/murmur_button.dart';
import '../domain/idea.dart';
import 'ideas_controller.dart';

/// Fenêtre de titre, partagée par le menu d'une idée et la proposition
/// affichée après une capture. Un échec est expliqué dans un message.
Future<void> showRenameDialog(
  BuildContext context, {
  required Idea idea,
  required IdeasController controller,
}) async {
  final strings = StringsScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  var title = idea.title ?? '';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(strings.renameTitle),
      content: TextFormField(
        initialValue: title,
        autofocus: true,
        maxLength: 120,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: strings.renameHint),
        onChanged: (value) => title = value,
        onFieldSubmitted: (_) => Navigator.of(context).pop(true),
      ),
      actions: [
        MurmurButton(
          variant: MurmurButtonVariant.text,
          onPressed: () => Navigator.of(context).pop(false),
          label: strings.cancel,
        ),
        MurmurButton(
          onPressed: () => Navigator.of(context).pop(true),
          label: strings.save,
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await controller.rename(idea.id, title);
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('${strings.renameFailed} : $e')),
    );
  }
}
