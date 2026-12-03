import 'package:eduma_web/features/library/data/library_models.dart';
import 'package:test/test.dart';

void main() {
  group('LibraryCatalogLogic', () {
    test('parseDocumentsPage extracts metadata and pagination', () {
      final page = LibraryCatalogLogic.parseDocumentsPage(
        {
          'documents': [
            {
              '_id': 'doc-1',
              'title': 'Linear Algebra Done Right',
              'author': 'Sheldon Axler',
              'category': 'Mathematics',
              'pageCount': 340,
              'sizeBytes': 2621440,
              'isVerified': true,
              'courseCodes': ['MTH201'],
            },
          ],
          'pagination': {'page': 1, 'totalPages': 3},
        },
        limit: 24,
      );

      expect(page.documents.length, 1);
      final doc = page.documents.first;
      expect(doc.title, 'Linear Algebra Done Right');
      expect(doc.formattedSize, '2.5 MB');
      expect(doc.isVerified, isTrue);
      expect(
        doc.resolvedFileUrl('https://api.example.com'),
        'https://api.example.com/library/documents/doc-1/file.pdf',
      );
      expect(page.hasMore, isTrue);
    });

    test('bookTintsFor deterministically resolves category tints', () {
      final mathDocA = LibraryDocument.fromMap({
        '_id': 'd1',
        'title': 'Calculus',
        'category': 'Mathematics',
      });
      final mathDocB = LibraryDocument.fromMap({
        '_id': 'd2',
        'title': 'Topology',
        'category': ' mathematics ',
      });

      final tintsA = LibraryCatalogLogic.bookTintsFor(mathDocA);
      final tintsB = LibraryCatalogLogic.bookTintsFor(mathDocB);
      expect(tintsA, equals(tintsB));
      expect(tintsA.main, startsWith('var(--eduma-accent-'));
      expect(tintsA.end, isNot(equals(tintsA.main)));
    });

    test('resolves non-pdf document URLs, progress, reviews, and submissions', () {
      final epub = LibraryDocument.fromMap({
        '_id': 'doc-2',
        'title': 'Cell Biology',
        'mimeType': 'application/epub+zip',
      });
      expect(epub.formatLabel, 'EPUB');
      expect(epub.isPdf, isFalse);
      expect(
        epub.resolvedFileUrl('https://api.example.com'),
        'https://api.example.com/library/documents/doc-2/file',
      );

      final page = LibraryCatalogLogic.parseDocumentsPage(
        {
          'categories': ['Anatomy', 'Biology'],
          'documents': [],
        },
        limit: 24,
      );
      expect(page.categories, ['Anatomy', 'Biology']);

      final review = LibraryReviewSummary.fromPayload({
        'summary': {'average': 4.5, 'count': 12},
        'myRating': 5,
      });
      expect(review.average, 4.5);
      expect(review.count, 12);
      expect(review.myRating, 5);

      final submission = LibrarySubmission.fromMap({
        '_id': 'sub-1',
        'status': 'in_review',
        'title': 'Neuroanatomy Notes',
      });
      expect(submission.isPending, isTrue);
      expect(submission.isApproved, isFalse);
    });
  });
}
