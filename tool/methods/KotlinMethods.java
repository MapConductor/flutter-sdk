import java.nio.file.*;
import java.util.*;
import com.intellij.openapi.util.Disposer;
import com.intellij.psi.PsiElement;
import com.intellij.psi.PsiErrorElement;
import com.intellij.psi.util.PsiTreeUtil;
import org.jetbrains.kotlin.cli.jvm.compiler.*;
import org.jetbrains.kotlin.config.CompilerConfiguration;
import org.jetbrains.kotlin.lexer.KtTokens;
import org.jetbrains.kotlin.psi.*;

class KotlinMethods {
    static String text(PsiElement e) {
        return e == null ? "" : e.getText().replaceAll("\\s+", " ");
    }

    static void collect(List<KtDeclaration> declarations, String owner,
                        String scope, boolean hidden, String location, String source) {
        for (var d : declarations) {
            boolean priv = hidden || d.hasModifier(KtTokens.PRIVATE_KEYWORD);
            if (d instanceof KtClassOrObject c) {
                boolean companion = c instanceof KtObjectDeclaration o && o.isCompanion();
                String nested = companion ? owner : (owner.isEmpty() ? "" : owner + ".") + c.getName();
                collect(c.getDeclarations(), nested, companion ? "companion" :
                        c instanceof KtObjectDeclaration ? "object" : "member", priv, location, source);
            } else if (d instanceof KtNamedFunction f && f.getName() != null) {
                int line = 1 + (int) source.substring(0, f.getTextOffset()).chars().filter(ch -> ch == 10).count();
                String result = text(f.getTypeReference());
                if (result.isEmpty()) result = f.hasBlockBody() ? "Unit" : "?";
                String visibility = priv ? "private" : d.hasModifier(KtTokens.INTERNAL_KEYWORD)
                        ? "internal" : d.hasModifier(KtTokens.PROTECTED_KEYWORD) ? "protected" : "public";
                var fields = new ArrayList<>(List.of(location, ""+line, owner, f.getName(), visibility,
                        scope, text(f.getReceiverTypeReference()), result, text(f.getTypeParameterList()),
                        text(f.getModifierList()), text(f.getValueParameterList())));
                for (var p : f.getValueParameters()) {
                    fields.add(p.getName());
                    fields.add((p.isVarArg() ? "vararg " : "") + text(p.getTypeReference()));
                    fields.add(text(p.getDefaultValue()));
                }
                System.out.println(String.join("\t", fields));
            }
        }
    }

    public static void main(String[] args) throws Exception {
        var disposable = Disposer.newDisposable();
        try {
            var env = KotlinCoreEnvironment.createForProduction(disposable,
                    new CompilerConfiguration(), EnvironmentConfigFiles.JVM_CONFIG_FILES);
            var factory = new KtPsiFactory(env.getProject(), false);
            for (var path : args) {
                String source = Files.readString(Path.of(path)).replace("\r", "").replace("\uFEFF", "");
                var file = factory.createFile(Path.of(path).getFileName().toString(), source);
                var error = PsiTreeUtil.findChildOfType(file, PsiErrorElement.class);
                if (error != null) throw new IllegalStateException(path + " " + error.getErrorDescription());
                collect(file.getDeclarations(), "", "top", false, path, source);
            }
        } finally {
            Disposer.dispose(disposable);
        }
    }
}
