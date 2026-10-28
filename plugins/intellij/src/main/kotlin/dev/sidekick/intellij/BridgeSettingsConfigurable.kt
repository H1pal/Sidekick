package dev.sidekick.intellij

import com.intellij.openapi.application.ApplicationManager
import com.intellij.openapi.options.Configurable
import com.intellij.openapi.options.ConfigurationException
import com.intellij.openapi.project.Project
import dev.sidekick.connection.*
import dev.sidekick.transport.BridgeToken
import java.awt.BorderLayout
import java.util.Arrays
import javax.swing.*

/** PasswordSafe is accessed only through the application service's IO child scope. */
class BridgeSettingsConfigurable(private val project: Project) : Configurable {
    private var panel: JPanel? = null
    private var enabled: JCheckBox? = null
    private var password: JPasswordField? = null
    private var status: JLabel? = null
    private var timer: Timer? = null
    override fun getDisplayName() = "Sidekick"
    override fun createComponent(): JComponent {
        val container = JPanel()
        container.layout = BoxLayout(container, BoxLayout.Y_AXIS)
        enabled = JCheckBox("이 프로젝트를 Sidekick에 연결").also { container.add(it) }
        container.add(JLabel("프로젝트 표시 이름과 JUnit 실행 상태만 공유합니다."))
        container.add(JLabel("앱에서 발급한 토큰 (비워 두면 저장된 토큰 사용)"))
        password = JPasswordField(64).also { it.accessibleContext.accessibleName = "Sidekick 인증 토큰"; container.add(it) }
        container.add(JLabel("별도의 IDEA 프로세스에는 각각 새 토큰을 사용하세요."))
        status = JLabel().also { container.add(it) }
        container.add(JButton("모든 프로젝트의 저장된 인증 토큰 삭제").also { button ->
            button.addActionListener {
                password?.text = ""
                ApplicationManager.getApplication().getService(BridgeConnectionService::class.java).deleteToken()
                refreshStatus()
            }
        })
        panel = JPanel(BorderLayout()).also { it.add(container, BorderLayout.NORTH) }
        reset()
        timer = Timer(500) { refreshStatus() }.also { it.start() }
        return requireNotNull(panel)
    }
    override fun isModified(): Boolean {
        val chars = password?.password ?: charArrayOf()
        return try { enabled?.isSelected != project.getService(ProjectConnectionSettings::class.java).enabled || chars.isNotEmpty() }
        finally { Arrays.fill(chars, '\u0000') }
    }
    override fun apply() {
        val chars = password?.password ?: charArrayOf()
        val token = try {
            if (chars.isEmpty()) null else try { BridgeToken.parse(String(chars)) }
            catch (_: dev.sidekick.transport.BridgeClientException) { throw ConfigurationException("토큰은 64자리 소문자 16진수여야 합니다.") }
        } finally { Arrays.fill(chars, '\u0000'); password?.text = "" }
        if (token != null) ApplicationManager.getApplication().getService(BridgeConnectionService::class.java).replaceToken(token)
        val settings = project.getService(ProjectConnectionSettings::class.java)
        if (enabled?.isSelected == true) {
            if (!project.getService(BridgeProjectLifecycle::class.java).enable())
                throw ConfigurationException("동시에 연결할 프로젝트는 최대 20개입니다.")
            settings.enabled = true
        } else {
            settings.enabled = false
            project.getServiceIfCreated(BridgeProjectLifecycle::class.java)?.disable()
        }
        refreshStatus()
    }
    override fun reset() {
        enabled?.isSelected = project.getService(ProjectConnectionSettings::class.java).enabled
        password?.text = ""
        refreshStatus()
    }
    private fun refreshStatus() {
        status?.text = if (!project.getService(ProjectConnectionSettings::class.java).enabled) "이 프로젝트는 연결하지 않습니다"
        else ApplicationManager.getApplication().getServiceIfCreated(BridgeConnectionService::class.java)?.status()?.text ?: "연결 중"
    }
    override fun disposeUIResources() {
        timer?.stop(); timer = null
        password?.text = ""; password = null
        enabled = null; status = null; panel = null
    }
}
