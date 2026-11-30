package app.sararak.sararak

import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity

class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 버튼 소리는 앱의 TapSound가 낸다. Flutter의 SystemSound.click은 이 뷰의 playSoundEffect로
        // 나가므로 여기서 끄면 NavigationBar처럼 enableFeedback을 끌 수 없는 위젯의 클릭음도 사라진다.
        window.decorView.isSoundEffectsEnabled = false
    }
}
