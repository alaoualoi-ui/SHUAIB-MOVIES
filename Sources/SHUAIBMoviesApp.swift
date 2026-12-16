
import SwiftUI
import AVKit
import Foundation

// MARK: - Movie Model

struct Movie: Identifiable {
    let id: String
    let title: String
    let year: String
}

// MARK: - Search Model

@MainActor
final class MovieSearchModel: ObservableObject {

    @Published var movies: [Movie] = []
    @Published var player: AVPlayer?
    @Published var loading = false
    @Published var message = ""

    func search(_ term: String) async {

        let query = term.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !query.isEmpty else {
            message = "اكتب اسم الفيلم أولاً"
            return
        }

        loading = true
        message = ""
        movies = []

        defer {
            loading = false
        }

        guard var components = URLComponents(
            string: "https://archive.org/advancedsearch.php"
        ) else {
            message = "خطأ في رابط البحث"
            return
        }

        components.queryItems = [
            URLQueryItem(
                name: "q",
                value: "\(query) AND mediatype:movies"
            ),
            URLQueryItem(name: "fl[]", value: "identifier"),
            URLQueryItem(name: "fl[]", value: "title"),
            URLQueryItem(name: "fl[]", value: "year"),
            URLQueryItem(name: "rows", value: "30"),
            URLQueryItem(name: "output", value: "json")
        ]

        guard let url = components.url else {
            message = "تعذر إنشاء رابط البحث"
            return
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 25

            let (data, _) = try await URLSession.shared.data(
                for: request
            )

            let json = try JSONSerialization.jsonObject(
                with: data
            )

            guard
                let root = json as? [String: Any],
                let response = root["response"] as? [String: Any],
                let docs = response["docs"] as? [[String: Any]]
            else {
                message = "استجابة البحث غير صحيحة"
                return
            }

            movies = docs.compactMap { item in

                guard let id = item["identifier"] as? String else {
                    return nil
                }

                return Movie(
                    id: id,
                    title: item["title"] as? String ?? id,
                    year: "\(item["year"] ?? "غير معروف")"
                )
            }

            if movies.isEmpty {
                message = "لم نجد أفلاماً في الأرشيف"
            }

        } catch {
            message = "تعذر البحث. تحقق من الإنترنت."
        }
    }

    // MARK: - Video Player

    func play(_ movie: Movie) async {

        message = "جاري تجهيز الفيديو..."

        guard let url = URL(
            string: "https://archive.org/metadata/\(movie.id)"
        ) else {
            message = "رابط الفيلم غير صحيح"
            return
        }

        do {
            let (data, _) = try await URLSession.shared.data(
                from: url
            )

            let json = try JSONSerialization.jsonObject(
                with: data
            )

            guard
                let root = json as? [String: Any],
                let files = root["files"] as? [[String: Any]]
            else {
                message = "تعذر الحصول على ملفات الفيلم"
                return
            }

            let video = files.first { file in
                let name = file["name"] as? String ?? ""

                return name.lowercased().hasSuffix(".mp4")
                    && !name.lowercased().contains("_thumb")
            }

            guard let filename = video?["name"] as? String else {
                message = "لا يوجد فيديو MP4 متاح"
                return
            }

            let encodedFilename = filename.addingPercentEncoding(
                withAllowedCharacters: .urlPathAllowed
            ) ?? filename

            guard let videoURL = URL(
                string: "https://archive.org/download/\(movie.id)/\(encodedFilename)"
            ) else {
                message = "رابط الفيديو غير صالح"
                return
            }

            let newPlayer = AVPlayer(url: videoURL)

            player?.pause()
            player = newPlayer
            newPlayer.play()

            message = ""

        } catch {
            message = "فشل تشغيل الفيديو"
        }
    }

    func stopPlayer() {
        player?.pause()
        player = nil
    }
}

// MARK: - Main Application

@main
struct SHUAIBMoviesApp: App {

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

// MARK: - Main Screen

struct ContentView: View {

    @StateObject private var model = MovieSearchModel()
    @State private var query = ""

    private let backgroundColor = Color(
        red: 0.025,
        green: 0.035,
        blue: 0.07
    )

    var body: some View {

        NavigationStack {

            ZStack {

                backgroundColor
                    .ignoresSafeArea()

                ScrollView {

                    VStack(spacing: 22) {

                        // LOGO

                        VStack(spacing: 8) {

                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 55))
                                .foregroundColor(.blue)

                            Text("SHUAIB MOVIES")
                                .font(.largeTitle.bold())
                                .foregroundColor(.white)

                            Text("اكتشف عالم الأفلام")
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 30)

                        // SEARCH BAR

                        HStack(spacing: 10) {

                            TextField(
                                "ابحث عن فيلم...",
                                text: $query
                            )
                            .foregroundColor(.white)
                            .padding()
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .onSubmit {
                                searchMovie(query)
                            }

                            Button {
                                searchMovie(query)
                            } label: {

                                Image(systemName: "magnifyingglass")
                                    .font(.title2)
                                    .foregroundColor(.white)
                                    .padding(15)
                                    .background(Color.blue)
                                    .cornerRadius(12)
                            }
                            .disabled(model.loading)
                        }
                        .background(Color.white.opacity(0.09))
                        .cornerRadius(14)

                        // MOVIE CATEGORIES

                        VStack(alignment: .leading, spacing: 14) {

                            Text("تصنيفات الأفلام")
                                .font(.title2.bold())
                                .foregroundColor(.white)

                            // ADULT THEMES

                            Button {
                                searchMovie(
                                    "horror OR thriller OR crime OR drama"
                                )
                            } label: {

                                HStack(spacing: 14) {

                                    Image(systemName: "18.circle.fill")
                                        .font(.system(size: 35))

                                    VStack(alignment: .leading, spacing: 5) {

                                        Text("أفلام +18")
                                            .font(.headline)

                                        Text("رعب • إثارة • جريمة • دراما")
                                            .font(.caption)
                                            .foregroundColor(.white.opacity(0.8))
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.left")
                                }
                                .foregroundColor(.white)
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(Color.red.opacity(0.75))
                                .cornerRadius(15)
                            }
                            .disabled(model.loading)

                            // ROMANCE

                            Button {
                                searchMovie("romance")
                            } label: {

                                HStack(spacing: 14) {

                                    Image(systemName: "heart.fill")
                                        .font(.system(size: 30))

                                    VStack(alignment: .leading, spacing: 5) {

                                        Text("أفلام رومانسية")
                                            .font(.headline)

                                        Text("حب • رومانسية • علاقات")
                                            .font(.caption)
                                            .foregroundColor(.white.opacity(0.8))
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.left")
                                }
                                .foregroundColor(.white)
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(Color.pink.opacity(0.75))
                                .cornerRadius(15)
                            }
                            .disabled(model.loading)
                        }

                        // LOADING

                        if model.loading {

                            ProgressView("جاري البحث...")
                                .tint(.blue)
                                .foregroundColor(.white)
                        }

                        // MESSAGES

                        if !model.message.isEmpty {

                            Text(model.message)
                                .foregroundColor(.orange)
                                .multilineTextAlignment(.center)
                        }

                        // VIDEO PLAYER

                        if let player = model.player {

                            VStack(alignment: .leading, spacing: 12) {

                                Text("مشغل SHUAIB")
                                    .font(.headline)
                                    .foregroundColor(.white)

                                VideoPlayer(player: player)
                                    .frame(height: 230)
                                    .cornerRadius(14)

                                Button("إيقاف الفيديو") {
                                    model.stopPlayer()
                                }
                                .foregroundColor(.red)
                            }
                        }

                        // SEARCH RESULTS

                        if !model.movies.isEmpty {

                            HStack {

                                Text("نتائج البحث")
                                    .font(.title2.bold())
                                    .foregroundColor(.white)

                                Spacer()

                                Text("\(model.movies.count) فيلم")
                                    .foregroundColor(.gray)
                            }

                            ForEach(model.movies) { movie in

                                Button {

                                    Task {
                                        await model.play(movie)
                                    }

                                } label: {

                                    HStack(spacing: 15) {

                                        Image(systemName: "film")
                                            .font(.system(size: 35))
                                            .foregroundColor(.blue)

                                        VStack(
                                            alignment: .leading,
                                            spacing: 7
                                        ) {

                                            Text(movie.title)
                                                .font(.headline)
                                                .foregroundColor(.white)
                                                .multilineTextAlignment(.leading)

                                            Text(movie.year)
                                                .font(.subheadline)
                                                .foregroundColor(.gray)

                                            Text("شاهد إذا كان متاحاً مجاناً")
                                                .font(.caption)
                                                .foregroundColor(.green)
                                        }

                                        Spacer()

                                        Image(
                                            systemName: "play.circle.fill"
                                        )
                                        .font(.system(size: 30))
                                        .foregroundColor(.blue)
                                    }
                                    .padding()
                                    .background(
                                        Color.white.opacity(0.08)
                                    )
                                    .cornerRadius(15)
                                }
                            }
                        }

                        // INFORMATION

                        VStack(spacing: 8) {

                            Text("SHUAIB MOVIES")
                                .foregroundColor(.blue)
                                .font(.headline)

                            Text("© 2026 SHUAIB")
                                .foregroundColor(.gray)

                            Text("المصدر: Internet Archive")
                                .foregroundColor(.gray)
                                .font(.caption)

                            Text(
                                "التصنيفات كلمات بحث وليست تصنيفاً عمرياً مؤكداً."
                            )
                            .foregroundColor(.gray)
                            .font(.caption)
                            .multilineTextAlignment(.center)

                            Text(
                                "المشاهدة تعتمد على توفر المحتوى وترخيصه."
                            )
                            .foregroundColor(.gray)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                        }
                        .padding(.top, 25)
                    }
                    .padding()
                }
            }
            .toolbar(.hidden)
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Search Action

    private func searchMovie(_ term: String) {

        query = term

        Task {
            await model.search(term)
        }
    }
}
