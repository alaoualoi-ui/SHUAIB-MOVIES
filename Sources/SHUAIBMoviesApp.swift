
import SwiftUI
import AVKit

struct Movie: Identifiable {
    let id: String
    let title: String
    let year: String
}

@MainActor
final class MovieSearchModel: ObservableObject {
    @Published var movies: [Movie] = []
    @Published var player: AVPlayer?
    @Published var loading = false
    @Published var message = ""

    func search(_ term: String) async {
        guard !term.trimmingCharacters(in: .whitespaces).isEmpty else {
            message = "اكتب اسم الفيلم أولاً"
            return
        }

        loading = true
        message = ""
        defer { loading = false }

        var components = URLComponents(
            string: "https://archive.org/advancedsearch.php"
        )!

        components.queryItems = [
            URLQueryItem(name: "q", value: "\(term) AND mediatype:movies"),
            URLQueryItem(name: "fl[]", value: "identifier"),
            URLQueryItem(name: "fl[]", value: "title"),
            URLQueryItem(name: "fl[]", value: "year"),
            URLQueryItem(name: "rows", value: "30"),
            URLQueryItem(name: "output", value: "json")
        ]

        do {
            let (data, _) = try await URLSession.shared.data(
                from: components.url!
            )

            let json = try JSONSerialization.jsonObject(
                with: data
            ) as! [String: Any]

            let response = json["response"] as? [String: Any]
            let docs = response?["docs"] as? [[String: Any]] ?? []

            movies = docs.compactMap { item in
                guard let id = item["identifier"] as? String else {
                    return nil
                }

                return Movie(
                    id: id,
                    title: item["title"] as? String ?? id,
                    year: "\(item["year"] ?? "")"
                )
            }

            if movies.isEmpty {
                message = "لم نعثر على نتائج مجانية"
            }

        } catch {
            message = "تعذر البحث. تحقق من الإنترنت."
        }
    }

    func play(_ movie: Movie) async {
        message = "جاري تجهيز الفيديو..."

        do {
            let url = URL(
                string: "https://archive.org/metadata/\(movie.id)"
            )!

            let (data, _) = try await URLSession.shared.data(from: url)

            let json = try JSONSerialization.jsonObject(
                with: data
            ) as! [String: Any]

            let files = json["files"] as? [[String: Any]] ?? []

            let video = files.first { file in
                let name = file["name"] as? String ?? ""
                let format = file["format"] as? String ?? ""

                return name.lowercased().hasSuffix(".mp4")
                    && !name.lowercased().contains("_thumb")
                    && format.lowercased().contains("mpeg4")
            }

            guard let filename = video?["name"] as? String,
                  let encoded = filename.addingPercentEncoding(
                    withAllowedCharacters: .urlPathAllowed
                  ),
                  let videoURL = URL(
                    string: "https://archive.org/download/\(movie.id)/\(encoded)"
                  ) else {
                message = "لا يوجد فيديو MP4 متاح لهذا الفيلم"
                return
            }

            player = AVPlayer(url: videoURL)
            player?.play()
            message = ""

        } catch {
            message = "تعذر تشغيل الفيديو"
        }
    }
}

struct SHUAIBMoviesApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @StateObject private var model = MovieSearchModel()
    @State private var query = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.07)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        Text("SHUAIB MOVIES")
                            .font(.largeTitle.bold())
                            .foregroundColor(.blue)

                        Text("اكتشف الأفلام المجانية")
                            .foregroundColor(.white)

                        HStack {
                            TextField("اكتب اسم الفيلم...", text: $query)
                                .foregroundColor(.white)
                                .padding()

                            Button {
                                Task {
                                    await model.search(query)
                                }
                            } label: {
                                Image(systemName: "magnifyingglass")
                                    .foregroundColor(.white)
                                    .padding()
                                    .background(Color.blue)
                                    .cornerRadius(12)
                            }
                        }
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(12)

                        if model.loading {
                            ProgressView()
                                .tint(.blue)
                        }

                        Text(model.message)
                            .foregroundColor(.orange)

                        if let player = model.player {
                            VideoPlayer(player: player)
                                .frame(height: 230)
                                .cornerRadius(14)
                        }

                        ForEach(model.movies) { movie in
                            Button {
                                Task {
                                    await model.play(movie)
                                }
                            } label: {
                                HStack {
                                    Image(systemName: "film")
                                        .font(.largeTitle)
                                        .foregroundColor(.blue)

                                    VStack(alignment: .leading) {
                                        Text(movie.title)
                                            .font(.headline)
                                            .foregroundColor(.white)

                                        Text(movie.year)
                                            .foregroundColor(.gray)

                                        Text("مجاني - حسب الترخيص")
                                            .font(.caption)
                                            .foregroundColor(.green)
                                    }

                                    Spacer()

                                    Image(systemName: "play.circle.fill")
                                        .font(.title)
                                        .foregroundColor(.blue)
                                }
                                .padding()
                                .background(Color.white.opacity(0.08))
                                .cornerRadius(14)
                            }
                        }

                        Text("المصادر: Internet Archive")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    .padding()
                }
            }
            .toolbar(.hidden)
        }
        .preferredColorScheme(.dark)
    }
}
