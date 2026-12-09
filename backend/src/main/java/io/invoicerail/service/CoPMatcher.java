package io.invoicerail.service;

import java.util.Locale;

/**
 * Confirmation of Payee 的名称匹配。
 * 链上只存事实（名称与地址的绑定），这里负责"像不像"的判断。
 */
public final class CoPMatcher {

    private CoPMatcher() { }

    /** 归一化：全角转半角、去标点空白、转小写 */
    public static String normalize(String raw) {
        if (raw == null) {
            return "";
        }
        StringBuilder sb = new StringBuilder(raw.length());
        for (char c : raw.trim().toCharArray()) {
            if (c >= '\uFF01' && c <= '\uFF5E') {
                sb.append((char) (c - 0xFEE0));
            } else if (c == '\u3000') {
                sb.append(' ');
            } else {
                sb.append(c);
            }
        }
        String s = sb.toString().toLowerCase(Locale.ROOT);
        return s.replaceAll("[\\s\\p{Punct}，。、；：！？（）《》【】·]", "");
    }

    /** 相似度：1 - 编辑距离 / 最大长度 */
    public static double similarity(String a, String b) {
        String x = normalize(a);
        String y = normalize(b);
        if (x.isEmpty() && y.isEmpty()) {
            return 1.0;
        }
        if (x.isEmpty() || y.isEmpty()) {
            return 0.0;
        }
        int distance = levenshtein(x, y);
        return 1.0 - (double) distance / Math.max(x.length(), y.length());
    }

    public static String level(double similarity) {
        if (similarity >= 0.9999) {
            return "EXACT";
        }
        if (similarity >= 0.6) {
            return "PARTIAL";
        }
        return "NONE";
    }

    public static String advice(String level) {
        return switch (level) {
            case "EXACT" -> "Name matches. Safe to pay.";
            case "PARTIAL" -> "Names differ. Manual review recommended.";
            default -> "No matching payee. High risk, proceed with caution.";
        };
    }

    private static int levenshtein(String a, String b) {
        int[] prev = new int[b.length() + 1];
        int[] cur = new int[b.length() + 1];
        for (int j = 0; j <= b.length(); j++) {
            prev[j] = j;
        }
        for (int i = 1; i <= a.length(); i++) {
            cur[0] = i;
            for (int j = 1; j <= b.length(); j++) {
                int cost = a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1;
                cur[j] = Math.min(Math.min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
            }
            int[] tmp = prev;
            prev = cur;
            cur = tmp;
        }
        return prev[b.length()];
    }
}
