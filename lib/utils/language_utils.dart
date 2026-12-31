import 'package:stadtschreiber/l10n/app_localizations.dart';
import 'package:stadtschreiber/l10n/app_localizations_de.dart';
import 'package:stadtschreiber/l10n/app_localizations_en.dart';
import 'package:stadtschreiber/l10n/app_localizations_fr.dart';

int germanCompare(String a, String b) {
  String normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ß', 'ss');
  }

  return normalize(a).compareTo(normalize(b));
}

String getText(String textCode, {String? languageCode, String? countryCode}) {
  final AppLocalizations localization;

  if (languageCode == 'de' && countryCode == 'CH') {
    localization = AppLocalizationsDeCh();
  } else {
    switch (languageCode) {
      case 'en':
        localization = AppLocalizationsEn();
        break;
      case 'fr':
        localization = AppLocalizationsFr();
        break;
      case 'ch':
        localization = AppLocalizationsDeCh();
        break;
      case 'de':
      default:
        localization = AppLocalizationsDe();
        break;
    }
  }

  switch (textCode) {
    case 'aboutus':
      return localization.aboutus;
    case 'accept':
      return localization.accept;
    case 'activateAdminUITooltip':
      return localization.activateAdminUITooltip;
    case 'add':
      return localization.add;
    case 'addToList':
      return localization.addToList;
    case 'address':
      return localization.address;
    case 'apply':
      return localization.apply;
    case 'attention':
      return localization.attention;
    case 'authActionForbidden':
      return localization.authActionForbidden;
    case 'authCaptchaFailed':
      return localization.authCaptchaFailed;
    case 'authConfirmationLinkInvalid':
      return localization.authConfirmationLinkInvalid;
    case 'authConflict':
      return localization.authConflict;
    case 'authDatabaseUserCreationFailed':
      return localization.authDatabaseUserCreationFailed;
    case 'authDataStatus422':
      return localization.authDataStatus422;
    case 'authEmailConfirmationFailed':
      return localization.authEmailConfirmationFailed;
    case 'authEmailConfirmationSent':
      return localization.authEmailConfirmationSent;
    case 'authEmailNotAuthorized':
      return localization.authEmailNotAuthorized;
    case 'authEmailNotConfirmed':
      return localization.authEmailNotConfirmed;
    case 'authEmailNotValid':
      return localization.authEmailNotValid;
    case 'authEmailProviderDisabled':
      return localization.authEmailProviderDisabled;
    case 'authEmailRateLimit':
      return localization.authEmailRateLimit;
    case 'authFlowExpired':
      return localization.authFlowExpired;
    case 'authIdentityLinkFailed':
      return localization.authIdentityLinkFailed;
    case 'authInvalidCredentials':
      return localization.authInvalidCredentials;
    case 'authInvalidEmailAddress':
      return localization.authInvalidEmailAddress;
    case 'authInvalidLogin':
      return localization.authInvalidLogin;
    case 'authLoginFailed':
      return localization.authLoginFailed;
    case 'authLoginStatus400':
      return localization.authLoginStatus400;
    case 'authNetworkError':
      return localization.authNetworkError;
    case 'authOtpDisabled':
      return localization.authOtpDisabled;
    case 'authOtpExpired':
      return localization.authOtpExpired;
    case 'authPasswordResetFailed':
      return localization.authPasswordResetFailed;
    case 'authPasswordResetStatus400':
      return localization.authPasswordResetStatus400;
    case 'authPasswordUpdateFailed':
      return localization.authPasswordUpdateFailed;
    case 'authPasswordUpdateStatus400':
      return localization.authPasswordUpdateStatus400;
    case 'authPasswordUpdateStatus422':
      return localization.authPasswordUpdateStatus422;
    case 'authReauthenticationInvalid':
      return localization.authReauthenticationInvalid;
    case 'authReauthenticationNeeded':
      return localization.authReauthenticationNeeded;
    case 'authRegistrationFailed':
      return localization.authRegistrationFailed;
    case 'authRegistrationStatus400':
      return localization.authRegistrationStatus400;
    case 'authRegistrationStatus422':
      return localization.authRegistrationStatus422;
    case 'authRequestRateLimit':
      return localization.authRequestRateLimit;
    case 'authResendConfirmationEmail':
      return localization.authResendConfirmationEmail;
    case 'authRoleUpdateFailed':
      return localization.authRoleUpdateFailed;
    case 'authSamePassword':
      return localization.authSamePassword;
    case 'authServiceUnavailable':
      return localization.authServiceUnavailable;
    case 'authSessionExpired':
      return localization.authSessionExpired;
    case 'authSignupDisabled':
      return localization.authSignupDisabled;
    case 'authStatus429':
      return localization.authStatus429;
    case 'authUnexpectedFailure':
      return localization.authUnexpectedFailure;
    case 'authUserAlreadyExists':
      return localization.authUserAlreadyExists;
    case 'authUserBanned':
      return localization.authUserBanned;
    case 'authUserDeletionFailed':
      return localization.authUserDeletionFailed;
    case 'authWeakPassword':
      return localization.authWeakPassword;
    case 'back':
      return localization.back;
    case 'backToLogin':
      return localization.backToLogin;
    case 'backtowelcome':
      return localization.backtowelcome;
    case 'becomeTester':
      return localization.becomeTester;
    case 'cancel':
      return localization.cancel;
    case 'categories':
      return localization.categories;
    case 'changePassword':
      return localization.changePassword;
    case 'checkEmail':
      return localization.checkEmail;
    case 'close':
      return localization.close;
    case 'comments':
      return localization.comments;
    case 'confirmDeletionOfList1':
      return localization.confirmDeletionOfList1;
    case 'confirmDeletionOfList2':
      return localization.confirmDeletionOfList2;
    case 'confirmDeletionOfPoint':
      return localization.confirmDeletionOfPoint;
    case 'confirmEmail':
      return localization.confirmEmail;
    case 'confirmPassword':
      return localization.confirmPassword;
    case 'continueAsGuest':
      return localization.continueAsGuest;
    case 'continueAsGuestTooltip':
      return localization.continueAsGuestTooltip;
    case 'criterion':
      return localization.criterion;
    case 'dataProtectionStatement':
      return "Datenschutzerklärung";
    case 'deleteDate':
      return localization.deleteDate;
    case 'deleteList':
      return localization.deleteList;
    case 'deleteUser':
      return localization.deleteUser;
    case 'deleteUserAlert':
      return localization.deleteUserAlert;
    case 'deleteUserConfirmation':
      return localization.deleteUserConfirmation;
    case 'description':
      return localization.description;
    case 'done':
      return localization.done;
    case 'editArticle':
      return localization.editArticle;
    case 'editCategories':
      return localization.editCategories;
    case 'editCategory':
      return localization.editCategory;
    case 'editFavorite':
      return localization.editFavorite;
    case 'editFeatures':
      return localization.editFeatures;
    case 'editGeometryPoints':
      return localization.editGeometryPoints;
    case 'editGeometryPointsInstruction':
      return localization.editGeometryPointsInstruction;
    case 'editImageInformation':
      return localization.editImageInformation;
    case 'editLinks':
      return localization.editLinks;
    case 'editLocation':
      return localization.editLocation;
    case 'editProfile':
      return localization.editProfile;
    case 'editRatingCriterion':
      return localization.editRatingCriterion;
    case 'email':
      return localization.email;
    case 'emailAlreadyExists':
      return localization.emailAlreadyExists;
    case 'enterEmail':
      return localization.enterEmail;
    case 'enterName':
      return localization.enterName;
    case 'error':
      return localization.error;
    case 'favorites':
      return localization.favorites;
    case 'features':
      return localization.features;
    case 'filterCategories':
      return localization.filterCategories;
    case 'filterFeatures':
      return localization.filterFeatures;
    case 'finishDragMode':
      return localization.finishDragMode;
    case 'finishEditMode':
      return localization.finishEditMode;
    case 'geometryType':
      return localization.geometryType;

    case 'hello':
      return localization.hello;
    case 'importOSMTooltip':
      return localization.importOSMTooltip;
    case 'joinus1':
      return localization.joinus1;
    case 'joinus2':
      return localization.joinus2;
    case 'lengthOfPoiList':
      return localization.lengthOfPoiList;
    case 'line':
      return localization.line;
    case 'links':
      return localization.links;
    case 'localGuide':
      return localization.localGuide;
    case 'localGuideCommitment':
      return localization.localGuideCommitment;
    case 'localGuideCommitment1':
      return localization.localGuideCommitment1;
    case 'localGuideCommitment2':
      return localization.localGuideCommitment2;
    case 'localGuideCommitment3':
      return localization.localGuideCommitment3;
    case 'localGuideCommitment4':
      return localization.localGuideCommitment4;
    case 'localGuideCommitment5':
      return localization.localGuideCommitment5;
    case 'localGuideCommitment6':
      return localization.localGuideCommitment6;
    case 'localGuideCommitment7':
      return localization.localGuideCommitment7;
    case 'localGuideCommitment8':
      return localization.localGuideCommitment8;
    case 'localGuideDescription':
      return localization.localGuideDescription;
    case 'localGuideDescription2':
      return localization.localGuideDescription2;
    case 'localGuideRegistrationSuccess':
      return localization.localGuideRegistrationSuccess;
    case 'localGuideRequirementsNotAccepted':
      return localization.localGuideRequirementsNotAccepted;
    case 'location':
      return localization.location;
    case 'locationAndGeometrie':
      return localization.locationAndGeometrie;
    case 'login':
      return localization.login;
    case 'loginRequired':
      return localization.loginRequired;
    case 'logoutBackToWelcomeTooltip':
      return localization.logoutBackToWelcomeTooltip;
    case 'moveLocation':
      return localization.moveLocation;
    case 'moveMapMessage':
      return localization.moveMapMessage;
    case 'msgArticleEditError':
      return localization.msgArticleEditError;
    case 'msgImageEditError':
      return localization.msgImageEditError;
    case 'msgNewLogin':
      return localization.msgNewLogin;
    case 'msgRoleUpdate':
      return localization.msgRoleUpdate;
    case 'multipolygone':
      return localization.multipolygone;
    case 'myRating':
      return localization.myRating;
    case 'name':
      return localization.name;
    case 'newHere':
      return localization.newHere;
    case 'newList':
      return localization.newList;
    case 'newPassword':
      return localization.newPassword;
    case 'noEntries':
      return localization.noEntries;
    case 'noFavoritesListsAvailable':
      return localization.noFavoritesListsAvailable;
    case 'noGeometryPoints':
      return localization.noGeometryPoints;
    case 'noPoiFound':
      return localization.noPoiFound;
    case 'noPoiFoundWithTheseCriteria':
      return localization.noPoiFoundWithTheseCriteria;
    case 'note':
      return localization.note;
    case 'password':
      return localization.password;
    case 'passwordChanged':
      return localization.passwordChanged;
    case 'passwordForgotten':
      return localization.passwordForgotten;
    case 'passwordTooShort':
      return localization.passwordTooShort;
    case 'passwordsDoNotMatch':
      return localization.passwordsDoNotMatch;
    case 'poiNotFound':
      return localization.poiNotFound;
    case 'point':
      return localization.point;
    case 'polygone':
      return localization.polygone;
    case 'preferences':
      return localization.preferences;
    case 'processLink':
      return localization.processLink;
    case 'register':
      return localization.register;
    case 'registerAs':
      return localization.registerAs;
    case 'registerAsLocalGuide':
      return localization.registerAsLocalGuide;
    case 'registerAsLocalGuideTooltip':
      return localization.registerAsLocalGuideTooltip;
    case 'registerAsUser':
      return localization.registerAsUser;
    case 'registerTooltip':
      return localization.registerTooltip;
    case 'removeSelection':
      return localization.removeSelection;
    case 'resendConfirmationEmail':
      return localization.resendConfirmationEmail;
    case 'resetLinkSent':
      return localization.resetLinkSent;
    case 'results':
      return localization.results;
    case 'role':
      return localization.role;
    case 'save':
      return localization.save;
    case 'search':
      return localization.search;
    case 'searchRadius':
      return localization.searchRadius;
    case 'selectAll':
      return localization.selectAll;
    case 'selectCategory':
      return localization.selectCategory;
    case 'selectLanguage':
      return localization.selectLanguage;
    case 'selectLengthOfPoiList':
      return localization.selectLengthOfPoiList;
    case 'selectRatingCriterion':
      return localization.selectRatingCriterion;
    case 'setNewPassword':
      return localization.setNewPassword;
    case 'slogan':
      return localization.slogan;
    case 'toggleMapDesign':
      return localization.toggleMapDesign;
    case 'underConstruction':
      return localization.underConstruction;
    case 'upload':
      return localization.upload;
    case 'user':
      return localization.user;
    case 'username':
      return localization.userName;
    case 'usernameRequired':
      return localization.usernameRequired;
    case 'usernameTaken':
      return localization.usernameTaken;
    case 'userRegistrationInfo':
      return localization.userRegistrationInfo;

    case 'liabilityStatement':
      return 'Haftungshinweis';
    case 'guest':
      return "Gast";

    case 'editChangeRequests':
      return 'Bearbeite Change Requests';

    case 'searchByName':
      return 'Suche nach Name';
    case 'searchByAddress':
      return 'Suche nach Adresse';
    case 'searchByOSMTag':
      return 'Suche in OSM nach Tag';
    case 'searchByOSMName':
      return 'Suche in OSM nach Name';
    case 'byName':
      return 'Name';
    case 'byAddress':
      return 'Adresse';
    case 'byOSMTag':
      return 'in OSM nach Tag';
    case 'byOSMName':
      return 'in OSM nach Name';
    case 'markAsChecked':
      return 'Daten als überprüft markieren';
    case 'confirmPhotoRights':
      return 'Bildrechte bestätigen';
    case 'confirmPhotoRightsHeadline':
      return 'Bestätigung vor dem Hochladen erforderlich';
    case 'bucketList':
      return 'Bucket List';

    case 'confirmPhotoRightsText':
      return 'Ich bestätige, dass das Bild von mir oder einer mir bekannten Person aufgenommen wurde und dass ich über die erforderlichen Rechte und Einwilligungen verfüge, um es auf Stadtschreiber zu veröffentlichen. Gesichter von Personen, von denen ich keine Einwilligung eingeholt habe, habe ich unkenntlich gemacht, z.B. mit https://www.canva.com/features/photo-blur/.';

    case 'registrationEmailNotice':
      return "Falls für diese E-Mail-Adresse eine Registrierung möglich ist, erhältst du eine Bestätigungs-E-Mail. Wenn du bereits ein Konto besitzt, kannst du dich anmelden oder dein Passwort zurücksetzen.";
    case 'loginForBucketLists':
      return 'Melde dich an, um deine Bucket-Lists zu sehen oder registriere dich, um eigene Favoritenlisten zu erstellen.';
    case 'loginForFavoriteLists':
      return 'Melde dich an, um deine Favoriten Listen zu sehen oder registriere dich, um eigene Favoritenlisten zu erstellen.';

    case 'noPoisOnBucketList':
      return 'Keine Orte auf der Bucket List';

    case 'wannago':
      return 'Möchte ich besuchen';

    case 'wasthere':
      return 'Ich war da';

    case 'comeback':
      return 'Ich war da und komme wieder';

    case 'bucketNotInterested':
      return 'Interessiert mich nicht';

    case 'bucketStatusUpdateFailed':
      return 'Bucket-Status konnte nicht geändert werden';
    case 'hideSubcategories':
      return 'Sub-Kategorien ausblenden';

    case 'showSubcategories':
      return 'Sub-Kategorien einblenden';
    case 'claimOwnershipOrReportWrongData':
      return 'Ich möchte inkorrekte Daten melden oder ich bin Besitzer:in/Betreiber:in dieses Ortes und möchte die Kontrolle über die Datenpflege übernehmen';
    case 'contactUs':
      return 'Kontaktiere Stadtschreiber';
    case 'navigateViaGoogleMaps':
      return 'Navigiere zum Ort via Google Maps';
    default:
      return 'NO TEXT FOUND FOR $textCode';
  }
}
