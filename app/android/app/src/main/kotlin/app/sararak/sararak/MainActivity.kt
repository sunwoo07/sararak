package app.sararak.sararak

import android.media.AudioAttributes
import android.media.SoundPool
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : AudioServiceActivity() {
    private var sounds: SoundPool? = null
    private var pageId = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 탭 소리는 앱이 직접 낸다. Flutter의 SystemSound.click은 이 뷰의 playSoundEffect로
        // 나가므로 여기서 끄면 NavigationBar처럼 enableFeedback을 끌 수 없는 위젯의 클릭음도 사라진다.
        window.decorView.isSoundEffectsEnabled = false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // sonification: 무음과 진동 모드를 따른다. SoundPool은 오디오 포커스를 요청하지 않아 세션 음악을 멈추지 않는다.
        val pool = SoundPool.Builder()
            .setMaxStreams(2)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build()
        sounds?.release() // 같은 액티비티에 엔진이 다시 붙는 경우
        sounds = pool
        pageId = try {
            // APK 안 asset의 압축 여부와 상관없이 열리도록 캐시 파일로 복사해 불러온다
            val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/sfx/page.wav")
            val file = File(cacheDir, "page.wav")
            assets.open(key).use { input -> file.outputStream().use { input.copyTo(it) } }
            pool.load(file.path, 1)
        } catch (e: IOException) {
            0 // 소리 없이 동작
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.sararak.sararak/page_sound")
            .setMethodCallHandler { call, result ->
                if (call.method != "play") return@setMethodCallHandler result.notImplemented()
                // 액티비티가 내려간 뒤(엔진은 백그라운드 재생으로 살아 있음)에는 sounds가 null이라 무시된다
                if (pageId != 0) sounds?.play(pageId, 0.5f, 0.5f, 1, 0, 1f)
                result.success(null)
            }
    }

    override fun onDestroy() {
        sounds?.release()
        sounds = null
        super.onDestroy()
    }
}
