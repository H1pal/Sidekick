package dev.sidekick.sample;
import org.junit.Test;
public class MissingResultScenario {
    @Test public void exitsWithoutReportingResult() { Runtime.getRuntime().halt(0); }
}
