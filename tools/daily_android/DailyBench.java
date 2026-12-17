import ai.onnxruntime.*;
import java.nio.*;
import java.nio.file.*;
import java.util.*;

public final class DailyBench {
    static double elapsed(long start) {
        return (System.nanoTime() - start) / 1e6;
    }

    public static void main(String[] args) throws Exception {
        byte[] raw = Files.readAllBytes(Paths.get("ids.bin"));
        LongBuffer ids = ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN).asLongBuffer();
        long start = System.nanoTime();
        try (OrtEnvironment env = OrtEnvironment.getEnvironment();
             OrtSession.SessionOptions options = new OrtSession.SessionOptions()) {
            options.setIntraOpNumThreads(Integer.parseInt(args[0]));
            options.setInterOpNumThreads(1);
            options.addConfigEntry("session.disable_prepacking", "1");
            options.setCPUArenaAllocator(false);
            try (OrtSession session = env.createSession("daily-int8.onnx", options);
                 OnnxTensor tensor = OnnxTensor.createTensor(env, ids, new long[]{1, ids.remaining()})) {
                System.out.println("load_ms=" + elapsed(start));
                double[] samples = new double[20];
                for (int i = -1; i < samples.length; i++) {
                    start = System.nanoTime();
                    try (OrtSession.Result result = session.run(Collections.singletonMap("ids", tensor))) {
                        float[] scores = ((float[][]) result.get(0).getValue())[0];
                        double ms = elapsed(start);
                        if (i < 0) System.out.println("first_ms=" + ms + " logits=" + Arrays.toString(scores));
                        else samples[i] = ms;
                    }
                }
                Arrays.sort(samples);
                System.out.println("warm_p50_ms=" + (samples[9]+samples[10])/2 + " p95_ms=" + samples[18]);
                for (String line : Files.readAllLines(Paths.get("/proc/self/status")))
                    if (line.startsWith("VmRSS:") || line.startsWith("VmHWM:")) System.out.println(line);
            }
        }
    }
}
