import SwiftUI

struct ArticleListView: View {
  @EnvironmentObject private var model: ReaderModel
  @Environment(\.dismiss) private var dismiss
  let scope: ArticleScope
  @State private var visibleArticleIDs: Set<Int> = []
  @State private var hasLoadedArticles = false
  @State private var isConfirmingMarkAllRead = false

  private var articles: [Article] {
    model.articles(in: scope).filter { visibleArticleIDs.contains($0.id) }
  }

  var body: some View {
    List {
      if let error = model.errorMessage {
        Text(error).font(.footnote).foregroundStyle(FolioStyle.danger)
          .listRowSeparator(.hidden)
      }
      ForEach(articles) { article in
        NavigationLink {
          ArticleDetailView(articleID: article.id)
        } label: {
          ArticleRow(article: article)
        }
        .listRowInsets(.vertical, FolioStyle.Spacing.xs)
        .disabled(model.isSyncing)
        .contextMenu {
          Button("ここまでを既読にする") {
            guard let index = articles.firstIndex(where: { $0.id == article.id }) else { return }
            model.setRead(true, ids: articles.prefix(through: index).map(\.id))
          }
          .disabled(model.isSyncing)
        }
      }
    }
    .listStyle(.plain)
    .animation(.default, value: articles.map(\.id))
    .refreshable { await model.refreshFeeds() }
    .navigationTitle(scope.title)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItemGroup(placement: .bottomBar) {
        Spacer()
        Button("すべて既読", systemImage: "checkmark") {
          isConfirmingMarkAllRead = true
        }
        .disabled(model.isSyncing || articles.allSatisfy(\.isRead))
        .confirmationDialog(
          "すべての記事を既読にしますか？", isPresented: $isConfirmingMarkAllRead, titleVisibility: .visible
        ) {
          Button("すべて既読にする") {
            guard !model.isSyncing else { return }
            model.setRead(true, ids: articles.map(\.id))
            dismiss()
          }
          Button("Cancel", role: .cancel) {}
        }
        Spacer()
      }
    }
    .overlay {
      if articles.isEmpty && !model.isSyncing {
        ContentUnavailableView(
          "No articles", systemImage: "doc.text", description: Text("下に引いて同期してください．"))
      }
    }
    .onAppear {
      guard !hasLoadedArticles else { return }
      addUnreadArticles()
      hasLoadedArticles = true
    }
    .onChange(of: model.isSyncing) { _, isSyncing in
      if !isSyncing { addUnreadArticles() }
    }
  }

  /// 未読記事のIDリストを構築する
  private func addUnreadArticles() {
    visibleArticleIDs.formUnion(model.articles(in: scope).filter { !$0.isRead }.map(\.id))
  }
}

/// 1つの記事を表すリストアイテム
private struct ArticleRow: View {
  let article: Article
  /// 記事タイトルの高さ（長さによって動的に1行もしくは2行が表示される）
  @State private var titleHeight: CGFloat = 0
  @ScaledMetric(relativeTo: .subheadline) private var titleLineHeight: CGFloat = 18
  @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 70

  var body: some View {
    VStack(alignment: .leading, spacing: FolioStyle.Spacing.xs2) {
      HStack {
        Circle()
          .fill(article.isRead ? Color.clear : FolioStyle.accent)
          .frame(width: FolioStyle.Size.xs2, height: FolioStyle.Size.xs2)
          .accessibilityLabel(article.isRead ? "既読" : "未読")
        Text(article.feedTitle).lineLimit(1)
        Spacer()
        if let date = article.publicationDate {
          Text(date, format: .dateTime.year().month().day())
        }
      }
      .font(.caption)
      .foregroundStyle(.secondary)
      .lineHeight(.tight)
      Text(article.title)
        .font(.subheadline)
        .fontWeight(.regular)
        .lineLimit(2)
        .lineHeight(.normal)
        .background(
          GeometryReader { geometry in
            Color.clear.preference(key: TitleHeightKey.self, value: geometry.size.height)
          }
        )
        // タイトルの長さによって決定された高さをTitleHeightKeyの値として伝える
        .onPreferenceChange(TitleHeightKey.self) { titleHeight = $0 }
      Text(article.plainText)
        .font(.footnote)
        .fontWeight(.light)
        .foregroundStyle(.secondary)
        // タイトルが2行なら1行，タイトルが1行なら2行表示する
        .lineLimit(titleLineHeight * 1.5 < titleHeight ? 1 : 2)
        .lineHeight(.tight)
    }
    .frame(height: rowHeight, alignment: .top)
  }
}

/// 記事タイトルの高さを伝えるためのキー
private struct TitleHeightKey: PreferenceKey {
  static var defaultValue: CGFloat = 0
  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

#if DEBUG
  private let previewArticles = [
    Article(
      id: 1, feedID: 1, feedTitle: "Swift ニュース", title: "新しい記事が届きました",
      url: URL(string: "https://example.com/1"),
      content: "<p>記事の内容をここに表示します．フィードの更新をまとめて確認できます．</p>",
      publishedAt: "2026-12-10T08:00:00Z", isRead: false, version: 0),
    Article(
      id: 2, feedID: 2, feedTitle: "デザインの記録",
      title: "長いタイトルの記事を一覧で読みやすく表示するためのデザインについて考える",
      url: URL(string: "https://example.com/2"),
      content: "<p>タイトルが長い場合の本文の表示も確認できます．</p>",
      publishedAt: "2026-12-09T09:30:00Z", isRead: false, version: 0),
    Article(
      id: 3, feedID: 2, feedTitle: "簡素なフィード",
      title: "タイトルのみ",
      url: URL(string: "https://example.com/3"),
      content: "",
      publishedAt: "2026-12-09T09:30:00Z", isRead: false, version: 0),
  ]

  #Preview("記事一覧") {
    NavigationStack {
      ArticleListView(scope: .all)
    }
    .environmentObject(ReaderModel(previewArticles: previewArticles))
  }

  #Preview("記事がない場合") {
    NavigationStack {
      ArticleListView(scope: .all)
    }
    .environmentObject(ReaderModel(previewArticles: []))
  }

  #Preview("同期エラー") {
    let model: ReaderModel = {
      let model = ReaderModel(previewArticles: previewArticles)
      model.errorMessage = "サーバとの通信に失敗しました．"
      return model
    }()

    NavigationStack {
      ArticleListView(scope: .all)
    }
    .environmentObject(model)
  }

  #Preview("既読の記事行") {
    let article: Article = {
      var article = previewArticles[0]
      article.isRead = true
      return article
    }()
    List { ArticleRow(article: article) }
      .listStyle(.plain)
  }
#endif
