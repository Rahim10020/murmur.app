import 'idea.dart';

/// Filtres de la liste des idées. Chaque statut appartient à un seul filtre :
/// archiver ou terminer une idée la sort vraiment de « À revoir ».
enum IdeasFilter {
  toReview,
  inProgress,

  /// Terminées et archivées.
  putAway;

  static IdeasFilter of(IdeaStatus status) => switch (status) {
    IdeaStatus.toReview => toReview,
    IdeaStatus.inProgress => inProgress,
    IdeaStatus.done || IdeaStatus.archived => putAway,
  };
}
