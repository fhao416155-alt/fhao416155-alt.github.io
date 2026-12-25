from pathlib import Path

scheme = Path("poraneko-tabi-ios/PoranekoTabi.xcodeproj/xcshareddata/xcschemes/PoranekoTabi.xcscheme")
if not scheme.exists():
    scheme = Path("PoranekoTabi.xcodeproj/xcshareddata/xcschemes/PoranekoTabi.xcscheme")
text = scheme.read_text()
marker = "<StoreKitConfigurationFileReference"
test = text.split("<TestAction", 1)[1].split("</TestAction>", 1)[0]
wrong = 'identifier = "../PoranekoTabi/Resources/Products.storekit"'
right = 'identifier = "../../PoranekoTabi/Resources/Products.storekit"'
if wrong in text:
    text = text.replace(wrong, right)
    scheme.write_text(text)
if marker not in text.split("<TestAction", 1)[1].split("</TestAction>", 1)[0]:
    insert = (
        '      <StoreKitConfigurationFileReference identifier = "../../PoranekoTabi/Resources/Products.storekit">\n'
        "      </StoreKitConfigurationFileReference>\n"
    )
    head, rest = text.split("<TestAction", 1)
    action, tail = rest.split("</TestAction>", 1)
    text = head + "<TestAction" + action + insert + "   </TestAction>" + tail
    scheme.write_text(text)
print(scheme)
print(scheme.read_text())
