package dev.sidekick.sample;
import org.junit.Ignore;
import org.junit.Test;
public class IgnoredScenario {
    @Ignore("Intentional Sidekick ignored scenario") @Test public void skipped() {}
}
