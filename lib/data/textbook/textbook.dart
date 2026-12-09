import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

typedef TextbookQuery = ({String semester, String courseName});

class TextbookItem {
  const TextbookItem({
    required this.name,
    required this.author,
    required this.publisher,
    required this.isbn,
    required this.edition,
    required this.unitPrice,
    required this.courseName,
    required this.courseNature,
  });

  final String name;
  final String author;
  final String publisher;
  final String isbn;
  final String edition;
  final String unitPrice;
  final String courseName;
  final String courseNature;

  bool matchesQuery(String keyword) {
    final normalized = keyword.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return name.toLowerCase().contains(normalized) ||
        author.toLowerCase().contains(normalized) ||
        publisher.toLowerCase().contains(normalized) ||
        isbn.toLowerCase().contains(normalized) ||
        courseName.toLowerCase().contains(normalized);
  }
}

List<TextbookItem> parseTextbooks(JsonObject body) => [
  for (final item in featureArray(body))
    if (_parseTextbook(item) case final book when book.name.isNotEmpty) book,
];

TextbookItem _parseTextbook(Object? item) {
  final row = requireRow(item);
  return TextbookItem(
    name: readScalar(row, 'teachingMaterialName').trim(),
    author: readScalar(row, 'author').trim(),
    publisher: readScalar(row, 'publishingHouse').trim(),
    isbn: readScalar(row, 'isbn').trim(),
    edition: readScalar(row, 'edition').trim(),
    unitPrice: readScalar(row, 'unitPrice').trim(),
    courseName: readScalar(row, 'courseName').trim(),
    courseNature: readScalar(row, 'courseNature').trim(),
  );
}

List<String> parseTeachingCourseNames(JsonObject body) {
  final seen = <String>{};
  final names = <String>[];
  for (final item in featureArray(body)) {
    final row = requireRow(item);
    final name = readScalar(row, 'courseName').trim();
    if (name.isNotEmpty && seen.add(name)) {
      names.add(name);
    }
  }
  return List.unmodifiable(names);
}
