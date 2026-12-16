import SwiftUI

struct FeedListView: View {
  let snapshot: FeedSnapshot?
  let errorMessage: String?
  let refresh: () async -> Void
  let logout: () -> Void

  var body: some View {
    List {
      if let errorMessage {
        Section {
          Text(errorMessage).foregroundStyle(FolioStyle.danger).font(.footnote)
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
      }
      if let snapshot {
        Section {
          NavigationLink(value: ArticleScope.all) {
            FeedRow(title: "All", symbol: "tray.full", unreadCount: snapshot.unreadCount)
          }
          .listRowInsets(.vertical, FolioStyle.listRowVerticalInsets)
        }
        Section("Categories") {
          ForEach(snapshot.categories.filter { 0 < $0.unreadCount }) { category in
            if let id = Int(category.id) {
              NavigationLink(value: ArticleScope.category(id: id, title: category.title)) {
                FeedRow(title: category.title, symbol: "folder", unreadCount: category.unreadCount)
              }
              .listRowInsets(.vertical, FolioStyle.listRowVerticalInsets)
            }
          }
        }
        Section("Feeds") {
          ForEach(snapshot.feeds.filter { 0 < $0.unreadCount }) { feed in
            if let id = Int(feed.id) {
              NavigationLink(value: ArticleScope.feed(id: id, title: feed.title)) {
                FeedRow(
                  title: feed.title, symbol: "dot.radiowaves.left.and.right",
                  unreadCount: feed.unreadCount)
              }
              .listRowInsets(.vertical, FolioStyle.listRowVerticalInsets)
            }
          }
        }
      } else {
        ContentUnavailableView(
          "No feeds", systemImage: "tray", description: Text("Pull down to sync."))
      }
    }
    .listStyle(.grouped)
    .environment(\.defaultMinListRowHeight, 0)
    .animation(.default, value: snapshot?.categories.filter { 0 < $0.unreadCount }.map(\.id))
    .animation(.default, value: snapshot?.feeds.filter { 0 < $0.unreadCount }.map(\.id))
    .refreshable { await refresh() }
    .navigationDestination(for: ArticleScope.self) { scope in
      ArticleListView(scope: scope)
    }
    .navigationTitle("Feeds")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        NavigationLink {
          SettingsView(errorMessage: errorMessage, logout: logout)
        } label: {
          Label("Settings", systemImage: "gearshape")
        }
      }
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      SyncStatusText(syncedAt: snapshot?.syncedAt)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(uiColor: .systemGroupedBackground))
    }
  }
}

struct FeedRow: View {
  let title: String
  let symbol: String
  let unreadCount: Int

  var body: some View {
    HStack(spacing: FolioStyle.Spacing.sm) {
      Image(systemName: symbol)
        .foregroundStyle(.tint)
        .accessibilityHidden(true)
      Text(title)
        .lineLimit(1)
        .truncationMode(.tail)
      Spacer()
      UnreadCount(count: unreadCount)
    }
  }
}

private struct SyncStatusText: View {
  let syncedAt: Date?

  var body: some View {
    Group {
      if let syncedAt {
        Text("Last sync: \(syncedAt.formatted(date: .abbreviated, time: .shortened))")
      } else {
        Text("Not synced")
      }
    }
    .font(.footnote)
    .foregroundStyle(.secondary)
    .lineLimit(1)
  }
}

private struct UnreadCount: View {
  let count: Int

  var body: some View {
    Text(count, format: .number)
      .font(.subheadline.monospacedDigit())
      .foregroundStyle(.secondary)
      .accessibilityLabel("Unread count \(count)")
  }
}

#if DEBUG
  #Preview("フィード一覧") {
    NavigationStack {
      FeedListView(
        snapshot: FeedSnapshot(
          unreadCount: 15,
          categories: [
            .init(id: "1", title: "テクノロジー", unreadCount: 12),
            .init(id: "2", title: "デザイン", unreadCount: 3),
            .init(id: "3", title: "既読のみ", unreadCount: 0),
          ],
          feeds: [
            .init(id: "1", title: "Swift ニュース", unreadCount: 12),
            .init(id: "2", title: "デザインの記録と日々の発見を紹介するフィード", unreadCount: 3),
            .init(id: "3", title: "既読のフィード", unreadCount: 0),
          ],
          syncedAt: .now
        ),
        errorMessage: nil,
        refresh: {},
        logout: {}
      )
    }
    .environmentObject(ReaderModel(previewArticles: []))
  }

  #Preview("未同期") {
    NavigationStack {
      FeedListView(snapshot: nil, errorMessage: nil, refresh: {}, logout: {})
    }
    .environmentObject(ReaderModel(previewArticles: []))
  }

  #Preview("同期エラー") {
    NavigationStack {
      FeedListView(
        snapshot: FeedSnapshot(
          unreadCount: 5,
          categories: [.init(id: "1", title: "テクノロジー", unreadCount: 5)],
          feeds: [.init(id: "1", title: "Swift ニュース", unreadCount: 5)],
          syncedAt: .now
        ),
        errorMessage: "サーバとの通信に失敗しました．",
        refresh: {},
        logout: {}
      )
    }
    .environmentObject(ReaderModel(previewArticles: []))
  }
#endif
