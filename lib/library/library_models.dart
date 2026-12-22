/// نماذج مكتبة رضا: الكتب، الأجزاء، الفصول، والعلامات.
///
/// نص أي كتاب مش جوه التطبيق. التطبيق بينزّل ملفات JSON من `LibraryCatalogue.baseUrl`
/// بعد ما المستخدم يشوف الحجم ويوافق، وبعد كده بيقرأها من الجهاز بدون إنترنت.
library;

import 'package:flutter/foundation.dart';

import '../quran/quran_models.dart' show arabicNumber;

/// ملف جزء واحد كما هو موصوف في الmanifest.
@immutable
class LibraryVolumeFile {
  const LibraryVolumeFile({
    required this.volume,
    required this.name,
    required this.bytes,
    required this.sha256,
    required this.chapters,
  });

  final int volume;

  /// اسم الملف جوه مجلد الكتاب، زي `v01.json`.
  final String name;
  final int bytes;
  final String sha256;
  final int chapters;

  static LibraryVolumeFile? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final Object? volume = json['volume'];
    final Object? name = json['name'];
    final Object? bytes = json['bytes'];
    if (volume is! num || name is! String || bytes is! num) return null;
    return LibraryVolumeFile(
      volume: volume.toInt(),
      name: name,
      bytes: bytes.toInt(),
      sha256: (json['sha256'] as String?) ?? '',
      chapters: (json['chapters'] as num?)?.toInt() ?? 0,
    );
  }
}

/// بيانات المصدر والطبعة، عشان المستخدم يعرف بيقرأ في إيه بالظبط.
@immutable
class LibrarySource {
  const LibrarySource({
    required this.corpus,
    required this.uri,
    required this.url,
    required this.meta,
  });

  /// اسم المدونة النصية، زي `OpenITI`.
  final String corpus;

  /// مُعرِّف النص جوه المدونة.
  final String uri;

  /// رابط النص الأصلي.
  final String url;

  /// بيانات الطبعة كما وردت في المصدر (المحقق، الناشر، الطبعة).
  final Map<String, String> meta;

  static LibrarySource fromJson(Object? json) {
    final Map<String, dynamic> map =
        json is Map<String, dynamic> ? json : <String, dynamic>{};
    final Map<String, String> meta = <String, String>{};
    final Object? rawMeta = map['meta'];
    if (rawMeta is Map) {
      for (final MapEntry<Object?, Object?> entry in rawMeta.entries) {
        if (entry.key is String && entry.value is String) {
          meta[entry.key! as String] = entry.value! as String;
        }
      }
    }
    return LibrarySource(
      corpus: (map['corpus'] as String?) ?? '',
      uri: (map['uri'] as String?) ?? '',
      url: (map['url'] as String?) ?? '',
      meta: meta,
    );
  }
}

/// رخصة النص. بتظهر للمستخدم جوه التطبيق، ومطلوبة شرط من شروط التوزيع.
@immutable
class LibraryLicence {
  const LibraryLicence({
    required this.id,
    required this.name,
    required this.url,
    required this.attribution,
  });

  final String id;
  final String name;
  final String url;
  final String attribution;

  static LibraryLicence fromJson(Object? json) {
    final Map<String, dynamic> map =
        json is Map<String, dynamic> ? json : <String, dynamic>{};
    return LibraryLicence(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      url: (map['url'] as String?) ?? '',
      attribution: (map['attribution'] as String?) ?? '',
    );
  }
}

/// كتاب كامل زي ما هو موصوف في الmanifest.
@immutable
class LibraryBook {
  const LibraryBook({
    required this.id,
    required this.title,
    required this.author,
    required this.authorDied,
    required this.editor,
    required this.publisher,
    required this.edition,
    required this.intro,
    required this.volumes,
    required this.chapters,
    required this.words,
    required this.totalBytes,
    required this.files,
    required this.source,
    required this.licence,
  });

  final String id;
  final String title;
  final String author;
  final String? authorDied;
  final String? editor;
  final String? publisher;
  final String? edition;
  final String? intro;

  /// عدد الأجزاء.
  final int volumes;

  /// عدد العناوين (فصول وأبواب).
  final int chapters;

  /// عدد الكلمات، عشان المستخدم يعرف قد إيه الكتاب كبير.
  final int words;

  /// الحجم الكلي بالبايت، بيظهر قبل التنزيل.
  final int totalBytes;
  final List<LibraryVolumeFile> files;
  final LibrarySource source;
  final LibraryLicence licence;

  /// سطر الطبعة اللي بيتعرض تحت العنوان.
  String get editionLine {
    final List<String> parts = <String>[
      if (authorDied case final String died) 'ت $died',
      if (editor case final String name) 'تحقيق $name',
      if (publisher case final String house) house,
      if (edition case final String value) value,
    ];
    return parts.join(' · ');
  }

  static LibraryBook? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final Object? id = json['id'];
    final Object? title = json['title'];
    if (id is! String || title is! String) return null;
    final List<LibraryVolumeFile> files = <LibraryVolumeFile>[];
    final Object? rawFiles = json['files'];
    if (rawFiles is List) {
      for (final Object? entry in rawFiles) {
        final LibraryVolumeFile? file = LibraryVolumeFile.fromJson(entry);
        if (file != null) files.add(file);
      }
    }
    return LibraryBook(
      id: id,
      title: title,
      author: (json['author'] as String?) ?? '',
      authorDied: json['authorDied'] as String?,
      editor: json['editor'] as String?,
      publisher: json['publisher'] as String?,
      edition: json['edition'] as String?,
      intro: json['intro'] as String?,
      volumes: (json['volumes'] as num?)?.toInt() ?? files.length,
      chapters: (json['chapters'] as num?)?.toInt() ?? 0,
      words: (json['words'] as num?)?.toInt() ?? 0,
      totalBytes: (json['totalBytes'] as num?)?.toInt() ??
          files.fold<int>(0, (int sum, LibraryVolumeFile f) => sum + f.bytes),
      files: files,
      source: LibrarySource.fromJson(json['source']),
      licence: LibraryLicence.fromJson(json['licence']),
    );
  }
}

/// فهرس المكتبة كامل.
@immutable
class LibraryManifest {
  const LibraryManifest({
    required this.schema,
    required this.generated,
    required this.attribution,
    required this.books,
  });

  final int schema;
  final String generated;
  final String attribution;
  final List<LibraryBook> books;

  LibraryBook? book(String id) {
    for (final LibraryBook book in books) {
      if (book.id == id) return book;
    }
    return null;
  }

  static LibraryManifest? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final Object? rawBooks = json['books'];
    if (rawBooks is! List) return null;
    final List<LibraryBook> books = <LibraryBook>[];
    for (final Object? entry in rawBooks) {
      final LibraryBook? book = LibraryBook.fromJson(entry);
      if (book != null && book.files.isNotEmpty) books.add(book);
    }
    if (books.isEmpty) return null;
    return LibraryManifest(
      schema: (json['schema'] as num?)?.toInt() ?? 1,
      generated: (json['generated'] as String?) ?? '',
      attribution: (json['attribution'] as String?) ?? '',
      books: books,
    );
  }
}

/// فصل واحد جوه جزء.
@immutable
class BookChapter {
  const BookChapter({
    required this.level,
    required this.title,
    required this.paragraphs,
    required this.page,
  });

  /// مستوى العنوان: ١ عنوان رئيسي، ٢ فرعي، وهكذا. بيتستخدم في تدرّج الفهرس.
  final int level;
  final String title;
  final List<String> paragraphs;

  /// رقم الصفحة في المطبوع لو معروف، عشان الإحالة.
  final int? page;

  bool get hasText => paragraphs.isNotEmpty;

  static BookChapter? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final List<String> paragraphs = <String>[];
    final Object? rawParas = json['p'];
    if (rawParas is List) {
      for (final Object? paragraph in rawParas) {
        if (paragraph is String && paragraph.trim().isNotEmpty) {
          paragraphs.add(paragraph);
        }
      }
    }
    return BookChapter(
      level: (json['l'] as num?)?.toInt() ?? 1,
      title: (json['t'] as String?) ?? '',
      paragraphs: paragraphs,
      page: (json['pg'] as num?)?.toInt(),
    );
  }
}

/// جزء واحد من كتاب، بعد ما اتنزّل واتقرأ.
@immutable
class BookVolume {
  const BookVolume({
    required this.bookId,
    required this.volume,
    required this.chapters,
  });

  final String bookId;
  final int volume;
  final List<BookChapter> chapters;

  int get words => chapters.fold<int>(
        0,
        (int sum, BookChapter chapter) =>
            sum + chapter.paragraphs.fold<int>(
              0,
              (int inner, String paragraph) => inner + paragraph.split(' ').length,
            ),
      );

  static BookVolume? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final Object? book = json['book'];
    final Object? volume = json['volume'];
    final Object? rawChapters = json['chapters'];
    if (book is! String || volume is! num || rawChapters is! List) return null;
    final List<BookChapter> chapters = <BookChapter>[];
    for (final Object? entry in rawChapters) {
      final BookChapter? chapter = BookChapter.fromJson(entry);
      if (chapter != null) chapters.add(chapter);
    }
    return BookVolume(
      bookId: book,
      volume: volume.toInt(),
      chapters: chapters,
    );
  }
}

/// علامة مرجعية على فصل.
@immutable
class Bookmark {
  const Bookmark({
    required this.bookId,
    required this.volume,
    required this.chapterIndex,
    required this.chapterTitle,
    required this.bookTitle,
    required this.snippet,
    required this.createdAtMs,
  });

  final String bookId;
  final int volume;
  final int chapterIndex;
  final String chapterTitle;
  final String bookTitle;
  final String snippet;
  final int createdAtMs;

  /// مُعرِّف فريد للعلامة، عشان الحذف يبقى بالظبط على اللي المستخدم شافه.
  String get key => '$bookId/$volume/$chapterIndex';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bookId': bookId,
        'volume': volume,
        'chapterIndex': chapterIndex,
        'chapterTitle': chapterTitle,
        'bookTitle': bookTitle,
        'snippet': snippet,
        'createdAtMs': createdAtMs,
      };

  static Bookmark? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final Object? bookId = json['bookId'];
    final Object? volume = json['volume'];
    final Object? chapterIndex = json['chapterIndex'];
    if (bookId is! String || volume is! num || chapterIndex is! num) return null;
    return Bookmark(
      bookId: bookId,
      volume: volume.toInt(),
      chapterIndex: chapterIndex.toInt(),
      chapterTitle: (json['chapterTitle'] as String?) ?? '',
      bookTitle: (json['bookTitle'] as String?) ?? '',
      snippet: (json['snippet'] as String?) ?? '',
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// آخر مكان وقف عنده المستخدم في كتاب.
@immutable
class ReadingPosition {
  const ReadingPosition({
    required this.bookId,
    required this.volume,
    required this.chapterIndex,
    required this.updatedAtMs,
  });

  final String bookId;
  final int volume;
  final int chapterIndex;
  final int updatedAtMs;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bookId': bookId,
        'volume': volume,
        'chapterIndex': chapterIndex,
        'updatedAtMs': updatedAtMs,
      };

  static ReadingPosition? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final Object? bookId = json['bookId'];
    final Object? volume = json['volume'];
    final Object? chapterIndex = json['chapterIndex'];
    if (bookId is! String || volume is! num || chapterIndex is! num) return null;
    return ReadingPosition(
      bookId: bookId,
      volume: volume.toInt(),
      chapterIndex: chapterIndex.toInt(),
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// حجم بالبايت بصيغة مقروءة، بأرقام عربية زي باقي التطبيق.
String formatBytes(int bytes) {
  if (bytes < 1024) return '${arabicNumber(bytes)} بايت';
  final double kb = bytes / 1024;
  if (kb < 1024) return '${arabicNumber(kb.round())} ك.ب';
  final double mb = kb / 1024;
  if (mb < 10) return '${arabicNumber(mb.toStringAsFixed(1))} م.ب';
  return '${arabicNumber(mb.round())} م.ب';
}
