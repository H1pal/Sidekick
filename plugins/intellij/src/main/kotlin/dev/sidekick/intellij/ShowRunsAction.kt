package dev.sidekick.intellij

import com.intellij.openapi.actionSystem.AnAction
import com.intellij.openapi.actionSystem.AnActionEvent
import com.intellij.openapi.ui.Messages
import com.intellij.openapi.ui.popup.JBPopupFactory

class ShowRunsAction : AnAction() {
    override fun actionPerformed(event: AnActionEvent) {
        val project = event.project ?: return
        val observer = project.getService(JUnitObserver::class.java)
        val runs = observer.snapshot().reversed()
        if (runs.isEmpty()) {
            Messages.showInfoMessage(project, "No local IDEA JUnit runs observed in this session. No server is connected.", "Sidekick Dev")
            return
        }
        JBPopupFactory.getInstance().createPopupChooserBuilder(runs)
            .setTitle("Sidekick Dev — local JUnit results")
            .setItemChosenCallback { run ->
                if (!observer.openResult(run.key)) {
                    Messages.showInfoMessage(project, "This result was closed, reused, or expired. Run the test again.", "Sidekick Dev")
                }
            }.createPopup().showInFocusCenter()
    }
}
