import Security
import SwiftUI
import UniformTypeIdentifiers

private enum SongKey {
  static let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "local.birding.DawnChorus",
    kSecAttrAccount as String: "Xeno-canto",
  ]
  static func read() -> String? {
    var request = query
    request[kSecReturnData as String] = true
    var item: CFTypeRef?
    guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess,
      let data = item as? Data
    else { return nil }
    return String(data: data, encoding: .utf8)
  }
  static func save(_ value: String) -> Bool {
    let update = [kSecValueData as String: Data(value.utf8)]
    let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
    if status == errSecItemNotFound {
      return SecItemAdd(query.merging(update) { _, v in v } as CFDictionary, nil) == errSecSuccess
    }
    return status == errSecSuccess
  }
  static func forget() -> Bool {
    let status = SecItemDelete(query as CFDictionary)
    return status == errSecSuccess || status == errSecItemNotFound
  }
}

struct StudyEditor: View {
  @ObservedObject var game: Session
  @ObservedObject var collection: CollectionModel
  let editing: StudySet?
  let initial: String
  let suggestedName: String
  @Environment(\.dismiss) private var dismiss
  @ViewState private var name = ""
  @ViewState private var input = ""
  @ViewState private var catalog: Catalog?
  @ViewState private var notice = ""
  @ViewState private var offline = false
  @ViewState private var filePicker = false
  @ViewState private var matches: [Taxon] = []
  @ViewState private var unknown: [String] = []
  @ViewState private var collapsed = Set<String>()
  @ViewState private var selected = Set<String>()
  @ViewState private var key = ""
  @ViewState private var remember = false
  @ViewState private var saved: [Bird] = []
  private enum Step { case entry, review, confirm, progress }
  @ViewState private var step = Step.entry
  private var title: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var chosen: [Taxon] { matches.filter { selected.contains($0.id) } }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text(step == .entry ? (editing == nil ? "New study set" : "Edit set") : title)
          .font(.system(size: 27, weight: .medium, design: .serif)).lineLimit(1)
        Spacer()
        if step != .progress { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction) }
      }
      TaxonomyCredit()
      if !notice.isEmpty { Text(notice).foregroundStyle(rust) }
      switch step {
      case .entry: entry
      case .review: review
      case .confirm: confirmation
      case .progress: progress
      }
    }.padding(24).frame(width: 560, height: 530, alignment: .topLeading)
      .background(paper).foregroundStyle(pine).tint(pine).preferredColorScheme(.light)
      .interactiveDismissDisabled(collection.busy)
      .task {
        name = editing?.name ?? suggestedName
        input = initial
        do { catalog = Catalog(try await Catalog.load(), library: game.birds) } catch {
          offline = true
          catalog = Catalog([], library: game.birds)
        }
      }
  }
  @ViewBuilder private var entry: some View {
    TextField("Set name, e.g. Backyard favorites", text: $name).textFieldStyle(.roundedBorder)
    Text("Copy the whole eBird bird list (⌘A, ⌘C) and paste here (⌘V), or enter one bird per line.")
    Button("Paste eBird page") {
      guard let catalog else { return }
      let board = NSPasteboard.general
      let birds = catalog.pageSpecies(
        board.string(forType: .string) ?? "", html: board.string(forType: .html) ?? "")
      guard !birds.isEmpty else {
        notice = "No birds found. Copy the page contents, not the address."
        return
      }
      let names = birds.map(\.comName).joined(separator: "\n")
      input = input.isEmpty ? names : input + "\n" + names
      notice = "Added \(birds.count) species from the clipboard. Duplicates are merged on review."
    }.disabled(catalog == nil)
    TextEditor(text: $input).font(.body).padding(6).background(
      .white, in: RoundedRectangle(cornerRadius: 8))
    if offline {
      Text(
        "Couldn’t load eBird. Only birds in your library can be matched. Reopen when online to retry."
      ).foregroundStyle(rust)
    }
    HStack {
      Button("Open text file…") { filePicker = true }
        .fileImporter(isPresented: $filePicker, allowedContentTypes: [.plainText]) { result in
          do {
            let file = try result.get()
            let allowed = file.startAccessingSecurityScopedResource()
            defer { if allowed { file.stopAccessingSecurityScopedResource() } }
            input = try String(contentsOf: file, encoding: .utf8)
            notice = ""
          } catch { notice = "Choose a UTF-8 plain text file." }
        }
      Spacer()
      if catalog == nil {
        ProgressView().controlSize(.small)
        Text("Loading bird names…")
      }
      Button("Review birds") {
        guard let catalog else { return }
        guard
          !collection.library.sets.contains(where: {
            $0.id != editing?.id && $0.name.caseInsensitiveCompare(title) == .orderedSame
          })
        else {
          notice = "That set name is taken. Choose another name."
          return
        }
        (matches, unknown) = catalog.parse(input)
        if matches.isEmpty && Catalog.looksLikePage(input) {
          notice = "No birds found. Copy the loaded page and try Paste eBird page."
          return
        }
        selected = Set(matches.map(\.id))
        notice = ""
        step = .review
      }.buttonStyle(.borderedProminent).disabled(title.isEmpty || input.isEmpty || catalog == nil)
    }
  }
  @ViewBuilder private var review: some View {
    HStack {
      Text("\(selected.count) of \(matches.count) selected").font(.headline)
      Spacer()
      Button("All") { selected = Set(matches.map(\.id)) }
      Button("Clear") { selected.removeAll() }
    }
    let groups = Dictionary(grouping: matches, by: \.familyComName)
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 10) {
        if !unknown.isEmpty {
          Text("Unmatched lines will be skipped. Go back to correct them.").bold()
          Text(unknown.joined(separator: "\n")).foregroundStyle(rust).textSelection(.enabled)
        }
        ForEach(groups.keys.sorted(), id: \.self) { family in
          let rows = groups[family] ?? []
          let ids = Set(rows.map(\.id))
          DisclosureGroup(
            isExpanded: Binding(
              get: { !collapsed.contains(family) },
              set: { if $0 { collapsed.remove(family) } else { collapsed.insert(family) } }
            )
          ) {
            ForEach(rows) { t in
              HStack {
                Toggle(t.comName, isOn: selection([t.id]))
                Spacer()
                let ready =
                  collection.library.existing(t).map { !collection.songs(for: $0).isEmpty } ?? false
                Text(ready ? "Playable" : "Needs songs").font(.caption)
                  .foregroundStyle(rust)
              }.padding(.leading, 20)
            }
          } label: {
            Toggle(
              "\(family) · \(selected.intersection(ids).count)/\(rows.count)", isOn: selection(ids)
            ).bold()
          }
          Divider()
        }
      }.padding(10)
    }.background(.white.opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
    HStack {
      Button("Back") { step = .entry }
      Spacer()
      Button("Review downloads") { step = .confirm }.buttonStyle(.borderedProminent).disabled(
        selected.isEmpty)
    }
  }
  private func selection(_ ids: Set<String>) -> Binding<Bool> {
    Binding(
      get: { ids.isSubset(of: selected) },
      set: { on in
        if on { selected.formUnion(ids) } else { selected.subtract(ids) }
      })
  }
  @ViewBuilder private var confirmation: some View {
    let existing = chosen.compactMap { collection.library.existing($0) }
    let additions = chosen.count - existing.count
    let photos = additions + existing.filter { !$0.hasPhoto }.count
    let songs = 3 * additions + existing.reduce(0) { $0 + collection.needed(for: $1) }
    let downloads = photos + songs > 0
    let playable = existing.filter { !collection.songs(for: $0).isEmpty }.count
    Text(
      "\(chosen.count) selected   ·   \(playable) playable   ·   \(chosen.count - playable) need songs"
    ).font(
      .headline)
    VStack(alignment: .leading, spacing: 10) {
      Label("\(photos) photos from Wikimedia Commons", systemImage: "photo")
      Label("Up to \(songs) songs from Xeno-canto", systemImage: "waveform")
      Text("Estimated download  ·  \(Double(photos)*0.25 + Double(songs)*0.55,specifier:"%.1f") MB")
        .foregroundStyle(rust)
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(
      pine.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    if songs > 0 {
      DownloadWarning(songs: songs)
      SecureField("Xeno-canto API key", text: $key).textFieldStyle(.roundedBorder)
      HStack {
        Toggle("Save in Keychain", isOn: $remember)
        Spacer()
        Button("Use saved key") {
          if let stored = SongKey.read() {
            key = stored
            notice = ""
          } else {
            notice = "No readable key in Keychain."
          }
        }
        Button("Forget key") {
          key = ""
          remember = false
          notice = SongKey.forget() ? "Saved key cleared." : "Couldn’t remove the key."
        }
      }
      Text("Your key goes only to Xeno-canto. Birds without playable songs are skipped.").font(
        .callout)
    }
    Spacer()
    HStack {
      Button("Back") {
        step = .review
        notice = ""
      }
      Spacer()
      if downloads { Button("Save without downloading") { commit(download: false) } }
      Button(downloads ? "Save & download" : "Save & study") { commit(download: downloads) }
        .buttonStyle(.borderedProminent).disabled(
          songs > 0 && key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
  }
  private func commit(download: Bool) {
    let secret = key.trimmingCharacters(in: .whitespacesAndNewlines)
    if download && remember && !secret.isEmpty && !SongKey.save(secret) {
      notice = "Couldn’t save the key. Uncheck Save in Keychain to continue."
      return
    }
    notice = ""
    key = ""
    saved = game.saveSet(name: title, taxa: chosen, editing: editing?.id)
    step = .progress
    collection.message = ""
    if download {
      collection.key = secret
      collection.fetch(scope: saved, photos: true)
    }
  }
  @ViewBuilder private var progress: some View {
    let ready = saved.filter { !collection.songs(for: $0).isEmpty }.count
    Text("\(ready) of \(saved.count) birds ready for practice").font(.headline)
    ProgressView(value: Double(ready), total: Double(max(1, saved.count)))
    ScrollView {
      Text(collection.message).frame(maxWidth: .infinity, alignment: .leading).textSelection(
        .enabled)
    }
    if collection.busy {
      Button("Stop download") { collection.task?.cancel() }
    } else {
      if ready < saved.count {
        Text("Your set is saved. Use Edit set to retry missing downloads.").foregroundStyle(rust)
      }
      HStack {
        Button("Field guide") {
          game.start()
          dismiss()
        }
        Spacer()
        Button("Study now") {
          game.start()
          dismiss()
          game.library = false
        }.disabled(ready == 0).buttonStyle(.borderedProminent)
      }
    }
  }
}
